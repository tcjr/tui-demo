import { relative } from 'node:path';
import type { Status, TestNode } from './test-store.gts';

export const STATUS_ICON: Record<Status, string> = {
  queued: '·',
  running: '◐',
  passed: '✔',
  failed: '✖',
  skipped: '○',
  todo: '…',
};

export const STATUS_COLOR: Record<Status, string> = {
  queued: '#64748b',
  running: '#eab308',
  passed: '#22c55e',
  failed: '#ef4444',
  skipped: '#94a3b8',
  todo: '#38bdf8',
};

export function formatDuration(ms: number | undefined): string {
  if (ms === undefined) return '';
  if (ms < 1) return '<1ms';
  if (ms < 1000) return `${Math.round(ms)}ms`;
  return `${(ms / 1000).toFixed(2)}s`;
}

export function displayPath(file: string, cwd = process.cwd()): string {
  const rel = relative(cwd, file);
  return rel && !rel.startsWith('..') ? rel : file;
}

export function displayName(node: TestNode): string {
  return node.kind === 'file' ? displayPath(node.file) : node.name;
}

/** One line of the test list: indentation, status icon, name and duration. */
export function rowLabel(node: TestNode): string {
  const duration = formatDuration(node.durationMs);
  return [
    '  '.repeat(node.depth),
    STATUS_ICON[node.status],
    ' ',
    displayName(node),
    duration ? ` (${duration})` : '',
  ].join('');
}
