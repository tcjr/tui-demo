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

/** One line of the test list, in pieces so each can be styled. */
export interface Row {
  node: TestNode;
  indent: number;
  icon: string;
  color: string;
  name: string;
  duration: string;
}

export function toRow(node: TestNode): Row {
  const duration = formatDuration(node.durationMs);
  return {
    node,
    indent: node.depth * 2,
    icon: STATUS_ICON[node.status],
    color: STATUS_COLOR[node.status],
    name: displayName(node),
    duration: duration ? `(${duration})` : '',
  };
}
