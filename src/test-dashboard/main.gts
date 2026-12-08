/**
 * Interactive node:test dashboard.
 *
 *   main.gts <files or globs…>
 *
 * At least one file or glob is required. Tests run with `run()` from
 * node:test in this process (each file in its own child process), in watch
 * mode, so the dashboard keeps the terminal to itself.
 */
import { glob } from 'node:fs/promises';
import { resolve } from 'node:path';
import { createCliRenderer } from '@opentui/core';
import { render } from 'opentui-ember';
import TestDashboard from './dashboard.gts';
import { TestRunner } from './runner.gts';
import { TestStore } from './test-store.gts';

const GLOB_CHARS = /[*?[\]{}]/;

async function resolveFiles(patterns: string[]): Promise<string[]> {
  const files = new Set<string>();
  for (const pattern of patterns) {
    if (!GLOB_CHARS.test(pattern)) {
      files.add(resolve(pattern));
      continue;
    }
    for await (const file of glob(pattern, {
      exclude: (name) => name === 'node_modules',
    })) {
      files.add(resolve(file));
    }
  }
  return [...files].sort();
}

const args = process.argv.slice(2);
if (args.length === 0) {
  console.error('Usage: main.gts <files or globs…>');
  process.exit(1);
}

const files = await resolveFiles(args);

if (files.length === 0) {
  console.error(`No test files match: ${args.join(' ')}`);
  process.exit(1);
}

const store = new TestStore();
const runner = new TestRunner(store, { files, watch: true });

const renderer = await createCliRenderer({ exitOnCtrlC: true });
renderer.once('destroy', () => {
  runner.stop();
  // The watcher and child processes are gone; don't wait on stray handles.
  setImmediate(() => process.exit(store.counts.failed > 0 ? 1 : 0));
});

await render(TestDashboard, renderer, { args: { store, controller: runner } });
runner.start();
