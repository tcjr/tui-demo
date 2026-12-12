// Precompiles src/**/*.gts to plain JS in dist/ so the package can run from
// node_modules (opentui-ember's loader won't compile files there).
import {
  copyFile,
  mkdir,
  readdir,
  readFile,
  rm,
  writeFile,
} from 'node:fs/promises';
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

const entries = await readdir(srcDir, { recursive: true, withFileTypes: true });
let compiledCount = 0;
let copiedCount = 0;

for (const entry of entries) {
  if (!entry.isFile()) continue;
  const relPath = relative(srcDir, join(entry.parentPath, entry.name));
  const filename = join(srcDir, relPath);

  if (/\.g[jt]s$/.test(relPath)) {
    const source = await readFile(filename, 'utf8');
    const compiled = transformEmberSourceSync(source, {
      filename,
      resolvePath,
    });
    const outFile = join(outDir, relPath.replace(/\.g[jt]s$/, '.js'));
    await mkdir(dirname(outFile), { recursive: true });
    await writeFile(outFile, compiled);
    compiledCount++;
  } else {
    const outFile = join(outDir, relPath);
    await mkdir(dirname(outFile), { recursive: true });
    await copyFile(filename, outFile);
    copiedCount++;
  }
}

console.log(
  `Compiled ${compiledCount} files and copied ${copiedCount} assets to ${relative(root, outDir)}/`,
);
