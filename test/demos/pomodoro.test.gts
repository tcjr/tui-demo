import assert from 'node:assert/strict';
import test from 'node:test';
import { ManualClock } from '@opentui/core/testing';
import { testRender } from 'opentui-ember/test-utils';
import Pomodoro, {
  bigText,
  formatClock,
  progressBar,
} from '../../src/demos/pomodoro.gts';

test('formatClock rounds up to whole seconds', () => {
  assert.equal(formatClock(25 * 60_000), '25:00');
  assert.equal(formatClock(59_001), '01:00');
  assert.equal(formatClock(1), '00:01');
  assert.equal(formatClock(0), '00:00');
});

test('bigText rows have the same width for every time', () => {
  const widths = new Set(
    ['00:00', '11:11', '25:00', '88:88'].flatMap((t) =>
      bigText(t).map((row) => row.length),
    ),
  );
  assert.deepEqual([...widths], [30]);
});

test('progressBar always fills exactly its width', () => {
  for (let f = 0; f <= 1; f += 0.013) {
    const { filled, empty } = progressBar(f, 30);
    assert.equal(filled.length + empty.length, 30, `fraction ${f}`);
  }
  assert.equal(progressBar(1, 10).filled, '█'.repeat(10));
  assert.equal(progressBar(0.05, 10).filled, '▌');
});

const SmallTimer = <template>
  <Pomodoro
    @focusMs={{10000}}
    @shortBreakMs={{4000}}
    @longBreakMs={{6000}}
    @sessionsPerRound={{2}}
  />
</template>;

async function setupTimer() {
  const clock = new ManualClock();
  const setup = await testRender(SmallTimer, { width: 80, height: 24, clock });
  const frame = async () => {
    await setup.settled();
    await setup.renderOnce();
    return setup.captureCharFrame();
  };
  const advance = async (ms: number) => {
    // Step in small slices so every animation tick gets to run.
    for (let t = 0; t < ms; t += 100) clock.advance(100);
    return frame();
  };
  const press = async (key: string) => {
    setup.mockInput.pressKey(key);
    return frame();
  };
  return { setup, frame, advance, press };
}

/** The big clock's top row for a given time, to look for in a frame. */
const clockRow = (time: string) => bigText(time)[0]!;
const hasClock = (frame: string, time: string) =>
  bigText(time).every((row) => frame.includes(row));

test('counts down live and keeps a stable layout', async () => {
  const { setup, frame, advance } = await setupTimer();

  try {
    const start = await frame();
    assert.match(start, /FOCUS/);
    assert.match(start, /RUNNING/);
    assert.ok(hasClock(start, '00:10'), `expected 00:10 in:\n${start}`);

    const later = await advance(3000);
    assert.ok(hasClock(later, '00:07'), `expected 00:07 in:\n${later}`);
    assert.match(later, /elapsed 00:03/);

    // The card's border sits on the same rows and columns as the time changes.
    const edges = (f: string) =>
      f
        .split('\n')
        .map((line) => [line.indexOf('╭'), line.indexOf('╰')].join(','));
    assert.deepEqual(edges(later), edges(start));
    assert.ok(clockRow('00:07').length === clockRow('00:10').length);
  } finally {
    await setup.dispose();
  }
});

test('space pauses and resumes, r resets', async () => {
  const { setup, advance, press } = await setupTimer();

  try {
    await advance(2000);
    let f = await press(' ');
    assert.match(f, /PAUSED/);

    f = await advance(3000);
    assert.ok(
      hasClock(f, '00:08'),
      `clock should not move while paused:\n${f}`,
    );

    f = await press(' ');
    assert.match(f, /RUNNING/);
    f = await advance(1000);
    assert.ok(hasClock(f, '00:07'), f);

    f = await press('r');
    assert.ok(hasClock(f, '00:10'), f);
    assert.match(f, /PAUSED/);
  } finally {
    await setup.dispose();
  }
});

test('cycles focus → short break → focus → long break', async () => {
  const { setup, advance } = await setupTimer();

  try {
    let f = await advance(10_000);
    assert.match(f, /SHORT BREAK/);
    assert.match(f, /completed 1/);
    assert.match(f, /session 1\/2/);

    f = await advance(4000);
    assert.match(f, /FOCUS/);
    assert.match(f, /session 2\/2/);

    f = await advance(10_000);
    assert.match(f, /LONG BREAK/);
    assert.match(f, /completed 2/);

    f = await advance(6000);
    assert.match(f, /FOCUS/);
    assert.match(f, /round 2/);
    assert.match(f, /session 1\/2/);
  } finally {
    await setup.dispose();
  }
});

test('n skips to the next phase and f speeds time up', async () => {
  const { setup, advance, press } = await setupTimer();

  try {
    let f = await press('n');
    assert.match(f, /SHORT BREAK/);

    f = await press('f');
    assert.match(f, /RUN ×60/);
    // 4 seconds of break pass in well under a real-time second.
    f = await advance(200);
    assert.match(f, /FOCUS/);
  } finally {
    await setup.dispose();
  }
});
