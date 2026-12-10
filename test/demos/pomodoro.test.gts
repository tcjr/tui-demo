import assert from 'node:assert/strict';
import test from 'node:test';
import { RGBA, fonts, measureText } from '@opentui/core';
import { ManualClock } from '@opentui/core/testing';
import { testRender } from 'opentui-ember/test-utils';
import Pomodoro, {
  CLOCK_FONT,
  formatClock,
} from '../../src/demos/pomodoro.gts';

/** Strips color tags from `@opentui/core`'s font definition for frame assertions. */
function renderedClockRows(time: string): string[] {
  const font = fonts[CLOCK_FONT];
  return Array.from({ length: font.lines }, (_, row) =>
    [...time]
      .map((ch) =>
        (font.chars[ch as keyof typeof font.chars]?.[row] ?? '').replace(
          /<\/?c\d+>/g,
          '',
        ),
      )
      .join(' '.repeat(font.letterspace_size)),
  );
}

test('formatClock rounds up to whole seconds', () => {
  assert.equal(formatClock(25 * 60_000), '25:00');
  assert.equal(formatClock(59_001), '01:00');
  assert.equal(formatClock(1), '00:01');
  assert.equal(formatClock(0), '00:00');
});

test('huge clock font has a constant width for every time', () => {
  const widths = new Set(
    ['00:00', '11:11', '25:00', '88:88', '01:23', '45:67', '99:99'].map(
      (t) => measureText({ text: t, font: CLOCK_FONT }).width,
    ),
  );
  assert.deepEqual([...widths], [60]);
});

const FOCUS_BG = RGBA.fromHex('#f87171').toString();
const TRACK_BG = RGBA.fromHex('#1e293b').toString();

test('progress bar fills proportionally as time elapses', async () => {
  const { setup, frame, advance } = await setupTimer();

  const barCells = () => {
    const line = setup
      .captureSpans()
      .lines.find((l) => l.spans.some((s) => s.text.includes('elapsed')));
    assert.ok(line, 'expected elapsed/progress bar row');
    let filled = 0;
    let empty = 0;
    for (const span of line.spans) {
      const bg = span.bg?.toString();
      if (bg === FOCUS_BG) filled += span.width;
      else if (bg === TRACK_BG) empty += span.width;
    }
    return { filled, empty };
  };

  try {
    await frame();
    const start = barCells();
    assert.equal(start.filled, 0);
    assert.equal(start.empty, 39);

    await advance(5000);
    const half = barCells();
    assert.equal(half.filled + half.empty, 39);
    assert.ok(half.filled >= 19 && half.filled <= 20, `half: ${half.filled}`);
  } finally {
    await setup.dispose();
  }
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

/** Checks that every row of the `huge` ASCII clock for `time` appears in the frame. */
const hasClock = (frame: string, time: string) =>
  renderedClockRows(time).every((row) => frame.includes(row));

test('counts down live and keeps a stable layout in 80x24', async () => {
  const { setup, frame, advance } = await setupTimer();

  try {
    const start = await frame();
    assert.match(start, /FOCUS/);
    assert.match(start, /RUNNING/);
    assert.match(start, /space pause\/resume/);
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
    assert.ok(start.includes('╭') && start.includes('╰'));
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
