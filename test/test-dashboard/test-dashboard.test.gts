import assert from 'node:assert/strict';
import { resolve } from 'node:path';
import test, { describe } from 'node:test';
import { settled, testRender } from 'opentui-ember/test-utils';
import TestDashboard from '../../src/test-dashboard/dashboard.gts';
import type { RunController } from '../../src/test-dashboard/runner.gts';
import {
  TestStore,
  type TestEvent,
} from '../../src/test-dashboard/test-store.gts';
import { unifiedDiff } from '../../src/test-dashboard/unified-diff.gts';

const FILE = resolve('test/math.test.mjs');

function assertionError(expected: unknown, actual: unknown) {
  const cause = Object.assign(new Error('Expected values to be equal'), {
    name: 'AssertionError',
    expected,
    actual,
    operator: 'deepStrictEqual',
  });
  cause.stack = `AssertionError: Expected values to be equal\n    at TestContext.<anonymous> (${FILE}:5:28)`;
  return Object.assign(new Error(cause.message), {
    failureType: 'testCodeFailure',
    cause,
  });
}

/**
 * The events `run()` emits for a file with one suite, in Node 26's order:
 * `test:dequeue` when a test begins, `test:start` just before its result.
 * The stream stops while `top` is still executing.
 */
function mathFileEvents(): TestEvent[] {
  const base = { file: FILE, entryFile: FILE };
  const suite = { ...base, testId: 1, parentId: 0, nesting: 0, name: 'math' };
  const adds = { ...base, testId: 2, parentId: 1, nesting: 1, name: 'adds' };
  const fails = { ...base, testId: 3, parentId: 1, nesting: 1, name: 'fails' };
  const skips = { ...base, testId: 4, parentId: 1, nesting: 1, name: 'skips' };
  const top = { ...base, testId: 5, parentId: 0, nesting: 0, name: 'top' };
  return [
    { type: 'test:enqueue', data: { ...base, name: FILE, nesting: 0 } },
    { type: 'test:dequeue', data: { ...base, name: FILE, nesting: 0 } },
    { type: 'test:stdout', data: { ...base, message: 'hello from adds\n' } },
    { type: 'test:stderr', data: { ...base, message: 'warning: careful\n' } },
    { type: 'test:enqueue', data: { ...suite, type: 'suite', line: 3 } },
    { type: 'test:enqueue', data: { ...top, type: 'test', line: 9 } },
    { type: 'test:enqueue', data: { ...adds, type: 'test', line: 4 } },
    { type: 'test:enqueue', data: { ...fails, type: 'test', line: 5 } },
    { type: 'test:enqueue', data: { ...skips, type: 'test', line: 6 } },
    { type: 'test:dequeue', data: { ...suite, type: 'suite' } },
    { type: 'test:dequeue', data: { ...adds, type: 'test' } },
    { type: 'test:start', data: suite },
    { type: 'test:start', data: adds },
    {
      type: 'test:pass',
      data: { ...adds, details: { type: 'test', duration_ms: 0.4 } },
    },
    // Node really does label some dequeued tests as suites.
    { type: 'test:dequeue', data: { ...fails, type: 'suite' } },
    { type: 'test:start', data: fails },
    {
      type: 'test:fail',
      data: {
        ...fails,
        details: {
          type: 'test',
          duration_ms: 1.6,
          error: assertionError({ a: 2, b: 'same' }, { a: 1, b: 'same' }),
        },
      },
    },
    { type: 'test:dequeue', data: { ...skips, type: 'test' } },
    { type: 'test:start', data: skips },
    {
      type: 'test:pass',
      data: { ...skips, skip: true, details: { type: 'test', duration_ms: 0 } },
    },
    {
      type: 'test:fail',
      data: {
        ...suite,
        details: {
          type: 'suite',
          duration_ms: 2.6,
          error: Object.assign(new Error('1 subtest failed'), {
            failureType: 'subtestsFailed',
          }),
        },
      },
    },
    { type: 'test:dequeue', data: { ...top, type: 'test' } },
  ];
}

function storeWith(events: TestEvent[]) {
  const store = new TestStore();
  events.forEach((event) => store.ingest(event));
  return store;
}

describe('TestStore', () => {
  test('builds a File -> Suite -> Test tree with statuses', () => {
    const store = storeWith(mathFileEvents());

    assert.equal(store.files.length, 1);
    const [file] = store.files;
    assert.equal(file!.kind, 'file');
    assert.deepEqual(
      file!.children.map((n) => [n.name, n.kind, n.status]),
      [
        ['math', 'suite', 'failed'],
        ['top', 'test', 'running'],
      ],
    );
    assert.deepEqual(
      file!.children[0]!.children.map((n) => [n.name, n.status]),
      [
        ['adds', 'passed'],
        ['fails', 'failed'],
        ['skips', 'skipped'],
      ],
    );
    assert.deepEqual(store.counts, {
      passed: 1,
      failed: 1,
      skipped: 1,
      running: 1,
      queued: 0,
      remaining: 1,
      total: 4,
    });
  });

  test('a test counts as running from dequeue until its result', () => {
    const store = new TestStore();
    const slow = {
      file: FILE,
      testId: 1,
      parentId: 0,
      nesting: 0,
      name: 'slow',
    };
    store.ingest({ type: 'test:enqueue', data: { ...slow, type: 'test' } });
    assert.equal(store.counts.queued, 1);
    assert.equal(store.counts.remaining, 1);

    store.ingest({ type: 'test:dequeue', data: { ...slow, type: 'suite' } });
    const node = store.getNode(`${FILE}#1`)!;
    assert.equal(node.status, 'running');
    assert.equal(node.kind, 'test', 'dequeue does not change the kind');
    assert.equal(store.files[0]!.status, 'running');
    assert.equal(store.counts.running, 1);

    store.ingest({ type: 'test:start', data: slow });
    store.ingest({
      type: 'test:pass',
      data: { ...slow, details: { type: 'test', duration_ms: 1500 } },
    });
    assert.equal(store.counts.running, 0);
    assert.equal(store.counts.remaining, 0);
    assert.equal(store.counts.passed, 1);

    // A late dequeue never moves a finished test back to running.
    store.ingest({ type: 'test:dequeue', data: slow });
    assert.equal(node.status, 'passed');
  });

  test('test:complete settles a test before its delayed test:pass', () => {
    const store = new TestStore();
    const t = { file: FILE, testId: 1, parentId: 0, nesting: 0, name: 'later' };
    store.ingest({ type: 'test:enqueue', data: { ...t, type: 'test' } });
    store.ingest({ type: 'test:dequeue', data: t });
    store.ingest({
      type: 'test:complete',
      data: {
        ...t,
        details: {
          type: 'test',
          duration_ms: 3,
          passed: false,
          error: assertionError(1, 2),
        },
      },
    });
    const node = store.getNode(`${FILE}#1`)!;
    assert.equal(node.status, 'failed');
    assert.equal(node.error?.expected, '1');
    assert.equal(store.counts.remaining, 0);

    // The held-back result arrives later and agrees.
    store.ingest({ type: 'test:start', data: t });
    store.ingest({
      type: 'test:fail',
      data: {
        ...t,
        details: { type: 'test', duration_ms: 3, error: assertionError(1, 2) },
      },
    });
    assert.equal(node.status, 'failed');
    assert.equal(store.counts.failed, 1);
  });

  test('keeps the assertion details and the captured output', () => {
    const store = storeWith(mathFileEvents());
    const fails = store.getNode(`${FILE}#3`)!;

    assert.equal(fails.durationMs, 1.6);
    assert.match(fails.error!.expected!, /a: 2/);
    assert.match(fails.error!.actual!, /a: 1/);
    assert.match(fails.error!.stack!, /math\.test\.mjs:5:28/);
    assert.deepEqual(
      store.files[0]!.logs.map((l) => l.stream),
      ['stdout', 'stderr'],
    );
  });

  test('the per-file summary settles the file’s status and duration', () => {
    const store = storeWith(mathFileEvents());
    assert.equal(store.files[0]!.status, 'running');

    store.ingest({
      type: 'test:summary',
      data: { file: FILE, success: false, duration_ms: 42 },
    });
    store.ingest({ type: 'test:summary', data: { duration_ms: 50 } });

    assert.equal(store.files[0]!.status, 'failed');
    assert.equal(store.files[0]!.durationMs, 42);
    assert.deepEqual(store.fileProgress, { done: 1, total: 1 });
    assert.equal(store.durationMs, 50);
    assert.equal(store.runState, 'idle');
  });

  test('a new watch cycle replaces the re-run file’s results', () => {
    const store = storeWith(mathFileEvents());
    store.ingest({ type: 'test:watch:drained', data: {} });
    assert.equal(store.runState, 'watching');

    store.ingest({ type: 'test:watch:restarted', data: {} });
    store.ingest({
      type: 'test:enqueue',
      data: { file: FILE, testId: 1, parentId: 0, name: 'math', type: 'suite' },
    });

    const [file] = store.files;
    assert.equal(store.runState, 'running');
    assert.equal(file!.logs.length, 0, 'old output is cleared');
    assert.deepEqual(
      file!.children.map((n) => [n.name, n.status]),
      [['math', 'queued']],
    );
    assert.equal(store.counts.failed, 0);
  });
});

test('unifiedDiff marks removed and added lines', () => {
  assert.equal(
    unifiedDiff('a\nb\nc', 'a\nx\nc'),
    '--- expected\n+++ actual\n@@ -1,3 +1,3 @@\n a\n-b\n+x\n c',
  );
});

describe('TestDashboard', () => {
  function fakeController() {
    const calls: string[] = [];
    const controller: RunController = {
      restart: () => calls.push('restart'),
      stop: () => calls.push('stop'),
    };
    return { calls, controller };
  }

  async function renderDashboard(store: TestStore, controller?: RunController) {
    const setup = await testRender(
      TestDashboard,
      { width: 120, height: 32 },
      { args: { store, controller } },
    );
    const frame = async () => {
      await settled();
      await setup.renderOnce();
      return setup.captureCharFrame();
    };
    const press = async (...keys: string[]) => {
      for (const key of keys) {
        setup.mockInput.pressKey(key);
        // A lone ESC is held briefly in case an escape sequence follows.
        if (key === 'ESCAPE') await new Promise((r) => setTimeout(r, 100));
        await settled();
      }
      return frame();
    };
    return { setup, frame, press };
  }

  test('shows live counts, the test tree and the failure details', async () => {
    const store = new TestStore();
    const { setup, frame, press } = await renderDashboard(store);
    try {
      assert.match(await frame(), /Waiting for tests/);

      // Events stream in after the first render.
      mathFileEvents().forEach((event) => store.ingest(event));
      let screen = await frame();
      assert.match(screen, /Passed 1/);
      assert.match(screen, /Failed 1/);
      assert.match(screen, /Skipped 1/);
      assert.match(screen, /Remaining 1/);
      assert.match(screen, /Files 0\/1/);
      assert.match(screen, /✔ adds/);
      assert.match(screen, /✖ fails/);
      assert.match(screen, /○ skips/);
      assert.match(screen, /◐ top/);

      // Down to "fails": file, math, adds, fails.
      screen = await press('j', 'j', 'j');
      assert.match(screen, /✖ failed · 2ms · test\/math\.test\.mjs:5/);
      assert.match(screen, /Expected values to be equal/);
      assert.match(screen, /-\s+a: 2/, 'diff shows the expected line');
      assert.match(screen, /\+\s+a: 1/, 'diff shows the actual line');
      assert.match(screen, /Stack trace/);
      assert.match(screen, /hello from adds/);
      assert.match(screen, /warning: careful/);
    } finally {
      await setup.dispose();
    }
  });

  test('f shows failures only and / filters by name', async () => {
    const store = storeWith(mathFileEvents());
    const { setup, press } = await renderDashboard(store);
    try {
      let screen = await press('f');
      assert.match(screen, /\[filter: failures only\]/);
      assert.match(screen, /✖ fails/);
      assert.doesNotMatch(screen, /✔ adds/);
      assert.doesNotMatch(screen, /◐ top/);

      screen = await press('f', '/', 'a', 'd', 'd');
      assert.match(screen, /\[filter: name ~ "add"\]/);
      assert.match(screen, /✔ adds/);
      assert.doesNotMatch(screen, /✖ fails/);

      // Enter keeps the filter; then esc clears it.
      screen = await press('RETURN', 'ESCAPE');
      assert.doesNotMatch(screen, /\[filter:/);
      assert.match(screen, /✖ fails/);
    } finally {
      await setup.dispose();
    }
  });

  test('r restarts the run and q stops it and destroys the renderer', async () => {
    const store = storeWith(mathFileEvents());
    const { calls, controller } = fakeController();
    const { setup, press } = await renderDashboard(store, controller);
    try {
      await press('r');
      assert.deepEqual(calls, ['restart']);

      setup.mockInput.pressKey('q');
      await setup.renderer.closed;
      assert.equal(calls.at(-1), 'stop');
      assert.equal(setup.renderer.isDestroyed, true);
    } finally {
      await setup.dispose();
    }
  });
});
