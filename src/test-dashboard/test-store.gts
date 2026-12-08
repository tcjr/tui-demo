import { cached, tracked } from '@glimmer/tracking';
import { inspect } from 'node:util';

/**
 * Reactive model of a node:test run, fed by the events of a `TestsStream`
 * (`run()` from `node:test`). Tests are kept as a File -> Suite -> Test tree.
 */

export type NodeKind = 'file' | 'suite' | 'test';
export type Status =
  'queued' | 'running' | 'passed' | 'failed' | 'skipped' | 'todo';
export type RunState = 'idle' | 'running' | 'watching' | 'aborted';

export interface TestErrorInfo {
  message: string;
  failureType?: string;
  /** Formatted `cause.expected`, when the failure was an assertion. */
  expected?: string;
  /** Formatted `cause.actual`, when the failure was an assertion. */
  actual?: string;
  stack?: string;
}

export interface LogLine {
  stream: 'stdout' | 'stderr';
  text: string;
}

/** The minimal shape of a `TestsStream` event this store understands. */
export interface TestEvent {
  type: string;
  // node:test's event payloads differ by type; the store reads them defensively.
  data?: any;
}

export class TestNode {
  @tracked status: Status = 'queued';
  @tracked durationMs: number | undefined = undefined;
  @tracked error: TestErrorInfo | undefined = undefined;
  @tracked logs: LogLine[] = [];
  @tracked children: TestNode[] = [];
  @tracked kind: NodeKind;
  @tracked line: number | undefined = undefined;

  constructor(
    readonly key: string,
    readonly file: string,
    readonly name: string,
    kind: NodeKind,
    readonly parent: TestNode | null,
  ) {
    this.kind = kind;
  }

  get depth(): number {
    return this.parent ? this.parent.depth + 1 : 0;
  }

  get isTerminal(): boolean {
    return this.status !== 'queued' && this.status !== 'running';
  }

  addChild(child: TestNode): void {
    this.children = [...this.children, child];
  }
}

export interface Counts {
  passed: number;
  failed: number;
  skipped: number;
  running: number;
  queued: number;
  /** Running plus queued: tests announced that have no result yet. */
  remaining: number;
  total: number;
}

export interface FileProgress {
  /** Files with a result (their per-file `test:summary` has arrived). */
  done: number;
  total: number;
}

export class TestStore {
  @tracked files: TestNode[] = [];
  @tracked runState: RunState = 'idle';
  /** Increments on every watch cycle (and on `reset()`). */
  @tracked cycle = 0;
  /** Duration reported by the run's final `test:summary`, if any. */
  @tracked reportedDurationMs: number | undefined = undefined;

  private nodes = new Map<string, TestNode>();
  /** Files whose results belong to a previous watch cycle. */
  private staleFiles = new Set<string>();

  /** Forget everything, e.g. before `r` restarts the run. */
  reset(): void {
    this.files = [];
    this.nodes.clear();
    this.staleFiles.clear();
    this.reportedDurationMs = undefined;
    this.runState = 'idle';
    this.cycle++;
  }

  @cached
  get counts(): Counts {
    const counts: Counts = {
      passed: 0,
      failed: 0,
      skipped: 0,
      running: 0,
      queued: 0,
      remaining: 0,
      total: 0,
    };
    for (const node of this.allNodes) {
      if (node.kind !== 'test') continue;
      counts.total++;
      switch (node.status) {
        case 'passed':
          counts.passed++;
          break;
        case 'failed':
          counts.failed++;
          break;
        case 'skipped':
        case 'todo':
          counts.skipped++;
          break;
        case 'running':
          counts.running++;
          break;
        case 'queued':
          counts.queued++;
          break;
      }
    }
    counts.remaining = counts.running + counts.queued;
    return counts;
  }

  /**
   * Every file is announced as soon as the run starts, but a file's tests only
   * once it begins, so file progress is the reliable measure of the whole run.
   */
  @cached
  get fileProgress(): FileProgress {
    return {
      done: this.files.filter((file) => file.isTerminal).length,
      total: this.files.length,
    };
  }

  /** Every node, depth first, in definition order. */
  @cached
  get allNodes(): TestNode[] {
    const out: TestNode[] = [];
    const walk = (node: TestNode) => {
      out.push(node);
      node.children.forEach(walk);
    };
    this.files.forEach(walk);
    return out;
  }

  /** Total run time: the reported duration, or the files finished so far. */
  @cached
  get durationMs(): number {
    if (this.reportedDurationMs !== undefined) return this.reportedDurationMs;
    return this.files.reduce((sum, file) => sum + (file.durationMs ?? 0), 0);
  }

  getNode(key: string): TestNode | undefined {
    return this.nodes.get(key);
  }

  ingest(event: TestEvent): void {
    const data = event.data ?? {};

    switch (event.type) {
      case 'test:watch:restarted':
        this.beginCycle();
        return;
      case 'test:watch:drained':
        this.runState = 'watching';
        // Results stay on screen; whatever re-runs next replaces them.
        for (const file of this.files) this.staleFiles.add(file.file);
        return;
      case 'test:summary':
        // Each file gets a summary of its own; the run-wide one has no `file`.
        if (typeof data.file === 'string') {
          const file = this.fileNode(data.file);
          file.status = data.success ? 'passed' : 'failed';
          if (typeof data.duration_ms === 'number') {
            file.durationMs = data.duration_ms;
          }
        } else if (typeof data.duration_ms === 'number') {
          this.reportedDurationMs = data.duration_ms;
          if (this.runState === 'running') this.runState = 'idle';
        }
        return;
      case 'test:stdout':
      case 'test:stderr':
        if (typeof data.file === 'string') {
          const file = this.fileNode(data.file);
          file.logs = [
            ...file.logs,
            {
              stream: event.type === 'test:stdout' ? 'stdout' : 'stderr',
              text: String(data.message ?? ''),
            },
          ];
        }
        return;
      case 'test:enqueue':
      case 'test:dequeue':
      case 'test:start':
      case 'test:complete':
      case 'test:pass':
      case 'test:fail':
        this.ingestTestEvent(event.type, data);
        return;
    }
  }

  private beginCycle(): void {
    for (const file of this.files) this.staleFiles.add(file.file);
    this.reportedDurationMs = undefined;
    this.runState = 'running';
    this.cycle++;
  }

  private ingestTestEvent(type: string, data: any): void {
    if (typeof data.file !== 'string') return;
    if (this.runState === 'watching') {
      // A test event after the stream drained means watch mode started a new
      // cycle (in case no `test:watch:restarted` event announced it).
      this.beginCycle();
    } else if (this.runState !== 'running') {
      this.runState = 'running';
    }

    const file = this.fileNode(data.file);

    // Process isolation wraps each file in a synthetic test named after it.
    if (data.name === data.file) {
      this.applyStatus(file, type, data);
      return;
    }

    const node = this.testNode(file, type, data);
    if (type === 'test:dequeue' && file.status === 'queued') {
      file.status = 'running';
    }
    if (type === 'test:enqueue') {
      if (data.type === 'suite') node.kind = 'suite';
      if (typeof data.line === 'number') node.line = data.line;
      return;
    }
    this.applyStatus(node, type, data);
  }

  private applyStatus(node: TestNode, type: string, data: any): void {
    if (typeof data.line === 'number' && node.kind !== 'file') {
      node.line = data.line;
    }
    // `test:dequeue` arrives as a test begins executing. Despite its name,
    // `test:start` arrives only when the test reports its result, just before
    // `test:pass` / `test:fail`. Neither should carry `type` over to the node:
    // dequeue events can report `type: "suite"` for plain tests.
    if (type === 'test:dequeue' || type === 'test:start') {
      // Events from child processes can arrive out of order: never move a
      // finished test back to running.
      if (!node.isTerminal) node.status = 'running';
      return;
    }
    const details = data.details ?? {};
    // `test:complete` arrives the moment a test finishes. With files running
    // in parallel, the matching `test:pass` / `test:fail` can be held back
    // until every earlier file has reported, so settle the test now.
    if (type === 'test:complete') {
      if (typeof details.passed !== 'boolean') return;
      type = details.passed ? 'test:pass' : 'test:fail';
    }
    if (type !== 'test:pass' && type !== 'test:fail') return;

    if (details.type === 'suite' && node.kind === 'test') node.kind = 'suite';
    if (typeof details.duration_ms === 'number') {
      node.durationMs = details.duration_ms;
    }
    if (type === 'test:fail') {
      node.status = 'failed';
      node.error = toErrorInfo(details.error);
    } else {
      node.status = data.skip ? 'skipped' : data.todo ? 'todo' : 'passed';
      node.error = undefined;
    }
  }

  private fileNode(path: string): TestNode {
    const key = `file:${path}`;
    let node = this.nodes.get(key);

    if (node && this.staleFiles.has(path)) {
      // First event for this file in a new watch cycle: drop its old results.
      this.staleFiles.delete(path);
      for (const old of [...this.nodes.keys()]) {
        if (old.startsWith(`${path}#`)) this.nodes.delete(old);
      }
      node.children = [];
      node.logs = [];
      node.error = undefined;
      node.durationMs = undefined;
      node.status = 'queued';
    }

    if (!node) {
      node = new TestNode(key, path, path, 'file', null);
      this.nodes.set(key, node);
      this.files = [...this.files, node];
    }
    return node;
  }

  private testNode(file: TestNode, type: string, data: any): TestNode {
    // testIds are unique per file (each file runs in its own process), so the
    // pair identifies a test; fall back to the name path if ids are missing.
    const id = data.testId ?? `${data.nesting}:${data.name}`;
    const key = `${file.file}#${id}`;
    let node = this.nodes.get(key);
    if (node) return node;

    const parent =
      (data.parentId && this.nodes.get(`${file.file}#${data.parentId}`)) ||
      file;
    const kind: NodeKind =
      (type === 'test:enqueue' && data.type === 'suite') ||
      data.details?.type === 'suite'
        ? 'suite'
        : 'test';
    node = new TestNode(key, file.file, String(data.name), kind, parent);
    this.nodes.set(key, node);
    parent.addChild(node);
    return node;
  }
}

function format(value: unknown): string {
  if (typeof value === 'string') return value;
  // One property per line, so the diff points at what differs.
  return inspect(value, { depth: 8, sorted: true, compact: false });
}

export function toErrorInfo(error: any): TestErrorInfo {
  if (!error || typeof error !== 'object') {
    return { message: String(error ?? 'Unknown failure') };
  }
  // node:test wraps the thrown value: the original error is `error.cause`.
  const cause = error.cause;
  const info: TestErrorInfo = {
    message: String(error.message ?? ''),
    failureType: error.failureType,
  };
  if (cause && typeof cause === 'object') {
    if (typeof cause.message === 'string' && cause.message) {
      info.message = cause.message;
    }
    if (typeof cause.stack === 'string') info.stack = cause.stack;
    if ('expected' in cause && 'actual' in cause) {
      info.expected = format(cause.expected);
      info.actual = format(cause.actual);
    }
  } else if (typeof cause === 'string' && cause) {
    info.message = cause;
  }
  info.stack ??= typeof error.stack === 'string' ? error.stack : undefined;
  return info;
}
