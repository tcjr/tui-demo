#!/usr/bin/env node
import { spawn } from 'node:child_process';
import { fileURLToPath } from 'node:url';

const loader = import.meta.resolve('opentui-ember/node-loader');
const entry = fileURLToPath(new URL('../dist/index.js', import.meta.url));

const child = spawn(
  process.execPath,
  ['--experimental-ffi', '--import', loader, entry, ...process.argv.slice(2)],
  { stdio: 'inherit' },
);

child.on('exit', (code, signal) => {
  if (signal) process.kill(process.pid, signal);
  else process.exit(code ?? 0);
});
