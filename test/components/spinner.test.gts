import assert from 'node:assert/strict';
import test from 'node:test';
import { ManualClock } from '@opentui/core/testing';
import { Box } from 'opentui-ember';
import { testRender } from 'opentui-ember/test-utils';
import Spinner, { createSplitFrames } from '../../src/components/spinner.gts';

const frames = ['alpha', 'bravo', 'charlie'];

const CustomSpinner = <template>
  <Spinner @frames={{frames}} @interval={{20}} />
</template>;

test('renders its custom frames and advances through them', async () => {
  const clock = new ManualClock();
  const setup = await testRender(CustomSpinner, {
    width: 20,
    height: 3,
    clock,
  });

  try {
    await setup.renderOnce();
    const first = frames.find((f) => setup.captureCharFrame().includes(f));
    assert.ok(first, 'one of the custom frames is shown');

    // Move time forward a few ticks; the spinner should show another frame.
    clock.advance(100);
    await setup.settled();
    await setup.renderOnce();
    await setup.settled();
    await setup.renderOnce();
    const later = setup.captureCharFrame();
    assert.ok(
      frames.some((f) => f !== first && later.includes(f)),
      `expected a frame other than "${first}", got:\n${later}`,
    );
  } finally {
    await setup.dispose();
  }
});

const NamedSpinner = <template><Spinner @name="line" /></template>;

test('renders a named cli-spinner', async () => {
  const setup = await testRender(NamedSpinner, { width: 10, height: 3 });

  try {
    await setup.renderOnce();
    // The "line" spinner's frames are - \ | /
    assert.match(setup.captureCharFrame(), /[-\\|/]/);
  } finally {
    await setup.dispose();
  }
});

const splitFrames = createSplitFrames('ab   ');

const CenteredSplitSpinner = <template>
  <Box @width={{15}} @alignItems="center">
    <Spinner @frames={{splitFrames}} @interval={{50}} />
  </Box>
</template>;

test('preserves leading, trailing, and consecutive spaces in spinner frames', async () => {
  const clock = new ManualClock();
  const setup = await testRender(CenteredSplitSpinner, {
    width: 15,
    height: 1,
    clock,
  });

  try {
    // Every frame in createSplitFrames('ab   ') is 5 columns wide, so centered
    // in a 15-col box it always starts at column 5.
    for (const expected of splitFrames.slice(0, 7)) {
      await setup.renderOnce();
      const line = setup.captureCharFrame().split('\n')[0]!;
      assert.equal(line.slice(5, 10), expected);

      clock.advance(50);
      await setup.settled();
      await setup.renderOnce();
      await setup.settled();
    }
  } finally {
    await setup.dispose();
  }
});
