import { run } from 'node:test';
import type { TestEvent, TestStore } from './test-store.gts';

/** What the dashboard needs to drive a run: `r` restarts, `q` stops. */
export interface RunController {
  restart(): void;
  stop(): void;
}

export interface RunnerOptions {
  files: string[];
  watch?: boolean;
  cwd?: string;
  /**
   * How many test files run at once. Default true: one fewer than the CPU
   * count, as `node --test` does (`run()` on its own runs one at a time).
   */
  concurrency?: boolean | number;
}

/**
 * Runs node:test in-process with `run()` and pipes every `TestsStream` event
 * into a `TestStore`. Each test file still runs in its own child process
 * (node:test's default isolation), so its output never reaches our terminal.
 */
export class TestRunner implements RunController {
  #abort: AbortController | undefined;
  /** Bumped on every start so events from an aborted stream are dropped. */
  #generation = 0;

  constructor(
    readonly store: TestStore,
    readonly options: RunnerOptions,
  ) {}

  start(): void {
    this.stop();
    const generation = ++this.#generation;
    const abort = new AbortController();
    this.#abort = abort;

    const stream = run({
      files: this.options.files,
      watch: this.options.watch ?? true,
      concurrency: this.options.concurrency ?? true,
      cwd: this.options.cwd,
      signal: abort.signal,
    });

    stream.on('data', (event: TestEvent) => {
      if (generation === this.#generation) this.store.ingest(event);
    });
    stream.on('error', (error: unknown) => {
      if (generation !== this.#generation) return;
      this.store.ingest({
        type: 'test:stderr',
        data: { file: '(runner)', message: `${String(error)}\n` },
      });
    });
  }

  restart(): void {
    this.stop();
    this.store.reset();
    this.start();
  }

  stop(): void {
    if (!this.#abort) return;
    this.#generation++;
    this.#abort.abort();
    this.#abort = undefined;
    this.store.runState = 'aborted';
  }
}
