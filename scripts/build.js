// Precompiles src/**/*.gts to plain JS in dist/ so the package can run from
// node_modules (opentui-ember's loader won't compile files there).
import { mkdir, readdir, readFile, rm, writeFile } from 'node:fs/promises';
import { createRequire } from 'node:module';
import { dirname, join, relative } from 'node:path';
import { fileURLToPath, pathToFileURL } from 'node:url';

const root = fileURLToPath(new URL('..', import.meta.url));
const srcDir = join(root, 'src');
const outDir = join(root, 'dist');

// ember-transform isn't in opentui-ember's exports map, so load it by path.
const require = createRequire(import.meta.url);
const emberPkg = dirname(require.resolve('opentui-ember/package.json'));
const {
  prepareEmberTransform,
  transformEmberSourceSync,
  resolveEmberVirtualImport,
} = await import(
  pathToFileURL(join(emberPkg, 'dist/scripts/ember-transform.js')).href
);

await prepareEmberTransform();

const resolvePath = (specifier) => {
  if (/^\.\.?\//.test(specifier) && /\.g[jt]s$/.test(specifier)) {
    return specifier.replace(/\.g[jt]s$/, '.js');
  }
  return resolveEmberVirtualImport(specifier);
};

await rm(outDir, { recursive: true, force: true });

const files = (await readdir(srcDir, { recursive: true })).filter((f) =>
  /\.g[jt]s$/.test(f),
);
for (const file of files) {
  const filename = join(srcDir, file);
  const source = await readFile(filename, 'utf8');
  const compiled = transformEmberSourceSync(source, { filename, resolvePath });
  const outFile = join(outDir, file.replace(/\.g[jt]s$/, '.js'));
  await mkdir(dirname(outFile), { recursive: true });
  await writeFile(outFile, compiled);
}

console.log(`Compiled ${files.length} files to ${relative(root, outDir)}/`);
