import assert from 'node:assert/strict';
import test from 'node:test';
import { RGBA } from '@opentui/core';
import { ManualClock } from '@opentui/core/testing';
import { Box, ScrollBox, Text } from 'opentui-ember';
import { testRender } from 'opentui-ember/test-utils';
import Gradient, {
  interpolateGradient,
  sampleGradientAt,
} from '../../src/components/gradient.gts';

const RED_TO_BLUE = ['#ff0000', '#0000ff'] as const;

function cellFg(
  spans: ReturnType<Awaited<ReturnType<typeof testRender>>['captureSpans']>,
  row: number,
  col: number,
): [number, number, number] {
  const line = spans.lines[row];
  assert.ok(line, `row ${row} exists`);
  let cursor = 0;
  for (const span of line.spans) {
    const end = cursor + span.width;
    if (col >= cursor && col < end) {
      const [r, g, b] = span.fg.toInts();
      return [r, g, b];
    }
    cursor = end;
  }
  assert.fail(`col ${col} not found in row ${row}`);
}

test('interpolateGradient interpolates linearly and cyclically', () => {
  const stops = [RGBA.fromHex('#ff0000'), RGBA.fromHex('#0000ff')];

  assert.deepEqual(interpolateGradient(stops, 0), [255, 0, 0]);
  assert.deepEqual(interpolateGradient(stops, 0.5), [128, 0, 128]);
  assert.deepEqual(interpolateGradient(stops, 1), [0, 0, 255]);

  // Cyclic wraps cleanly back from last stop to first stop.
  assert.deepEqual(interpolateGradient(stops, 0, true), [255, 0, 0]);
  assert.deepEqual(interpolateGradient(stops, 0.5, true), [0, 0, 255]);
  assert.deepEqual(interpolateGradient(stops, 1, true), [255, 0, 0]);
});

test('sampleGradientAt spans [0, 1] for horizontal, vertical, and diagonal angles', () => {
  assert.equal(sampleGradientAt(0, 0, 11, 5, 0), 0);
  assert.equal(sampleGradientAt(10, 0, 11, 5, 0), 1);

  assert.equal(sampleGradientAt(0, 0, 11, 5, 90), 0);
  assert.equal(sampleGradientAt(0, 4, 11, 5, 90), 1);

  assert.equal(sampleGradientAt(0, 0, 11, 5, 45), 0);
  assert.ok(Math.abs(sampleGradientAt(10, 4, 11, 5, 45) - 1) < 1e-9);
});

const HorizontalGradientBox = <template>
  <Box @style={{hash flexDirection="column" width=24 height=5}}>
    <Gradient
      @colors={{RED_TO_BLUE}}
      @border={{true}}
      @style={{hash width=20 height=3}}
    >
      <Text>Hello Gradient!</Text>
    </Gradient>
    <Text @fg="#00ff00">Outside</Text>
  </Box>
</template>;

test('applies horizontal gradient across border and nested text without affecting siblings', async () => {
  const setup = await testRender(HorizontalGradientBox, {
    width: 24,
    height: 5,
  });

  try {
    await setup.renderOnce();
    const spans = setup.captureSpans();

    // Left border starts pure red, right border ends pure blue.
    assert.deepEqual(cellFg(spans, 0, 0), [255, 0, 0]);
    assert.deepEqual(cellFg(spans, 0, 19), [0, 0, 255]);

    // Text inside row 1 transitions smoothly from red-heavy on the left to blue-heavy on the right.
    const leftText = cellFg(spans, 1, 1);
    const rightText = cellFg(spans, 1, 15);
    assert.ok(
      leftText[0] > 200 && leftText[2] < 40,
      `expected reddish left text, got ${leftText}`,
    );
    assert.ok(
      rightText[2] > 180 && rightText[0] < 80,
      `expected bluish right text, got ${rightText}`,
    );

    // Sibling text outside <Gradient> keeps its own color untouched.
    assert.deepEqual(cellFg(spans, 3, 0), [0, 255, 0]);
  } finally {
    await setup.dispose();
  }
});

const VerticalGradientBox = <template>
  <Gradient
    @colors={{RED_TO_BLUE}}
    @angle={{90}}
    @style={{hash flexDirection="column" width=10 height=3}}
  >
    <Text>Row0</Text>
    <Text>Row1</Text>
    <Text>Row2</Text>
  </Gradient>
</template>;

test('supports vertical gradient via @angle=90', async () => {
  const setup = await testRender(VerticalGradientBox, { width: 12, height: 4 });

  try {
    await setup.renderOnce();
    const spans = setup.captureSpans();
    assert.deepEqual(cellFg(spans, 0, 0), [255, 0, 0]);
    assert.deepEqual(cellFg(spans, 1, 0), [128, 0, 128]);
    assert.deepEqual(cellFg(spans, 2, 0), [0, 0, 255]);
  } finally {
    await setup.dispose();
  }
});

const AnimatedGradientBox = <template>
  <Gradient
    @colors={{RED_TO_BLUE}}
    @animated={{true}}
    @speed={{1}}
    @fps={{20}}
    @style={{hash width=10 height=1}}
  >
    <Text>AnimateMe!</Text>
  </Gradient>
</template>;

test('shifts colors over time when @animated is enabled', async () => {
  const clock = new ManualClock();
  const setup = await testRender(AnimatedGradientBox, {
    width: 12,
    height: 3,
    clock,
  });

  try {
    await setup.renderOnce();
    const before = cellFg(setup.captureSpans(), 0, 0);

    clock.advance(500);
    await setup.settled();
    await setup.renderOnce();
    const after = cellFg(setup.captureSpans(), 0, 0);

    assert.notDeepEqual(
      after,
      before,
      'leading cell color changes after animation ticks',
    );
  } finally {
    await setup.dispose();
  }
});

const ClippedGradientInScrollBox = <template>
  <Box @style={{hash flexDirection="column" width=24 height=5}}>
    <Text @fg="#00ff00">Header</Text>
    <ScrollBox @style={{hash height=2 width=24}}>
      <Gradient
        @colors={{RED_TO_BLUE}}
        @style={{hash flexDirection="column" width=20 height=4}}
      >
        <Text>Line1</Text>
        <Text>Line2</Text>
        <Text>Line3</Text>
        <Text>Line4</Text>
      </Gradient>
    </ScrollBox>
    <Text @fg="#00ff00">Footer</Text>
  </Box>
</template>;

test('clips post-processing to ancestor ScrollBox viewport bounds', async () => {
  const setup = await testRender(ClippedGradientInScrollBox, {
    width: 24,
    height: 5,
  });

  try {
    await setup.renderOnce();
    const spans = setup.captureSpans();

    // Header (row 0) and Footer (row 3) must remain green even though the Gradient box is taller than the ScrollBox.
    assert.deepEqual(cellFg(spans, 0, 0), [0, 255, 0]);
    assert.deepEqual(cellFg(spans, 3, 0), [0, 255, 0]);
    // Visible row inside ScrollBox gets the gradient.
    assert.deepEqual(cellFg(spans, 1, 0), [255, 0, 0]);
  } finally {
    await setup.dispose();
  }
});
