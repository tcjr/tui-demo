import assert from 'node:assert/strict';
import test from 'node:test';
import { testRender } from 'opentui-ember/test-utils';
import SpinnerFun from '../src/demos/spinner-fun.gts';

test('shows the header and a gallery of spinners', async () => {
  const setup = await testRender(SpinnerFun, { width: 120, height: 30 });

  try {
    await setup.renderOnce();
    const frame = setup.captureCharFrame();
    assert.match(frame, /Spinners \(\d+\)/);
    assert.match(frame, /Color:/);
    assert.match(frame, /dots/, 'a named spinner is labelled');
  } finally {
    await setup.dispose();
  }
});

test('number keys select a color preset', async () => {
  const setup = await testRender(SpinnerFun, { width: 120, height: 30 });

  try {
    const press = async (key: string) => {
      setup.mockInput.pressKey(key);
      await setup.settled();
      await setup.renderOnce();
      return setup.captureCharFrame();
    };

    // Whatever the starting color, the ▶ marker follows the key pressed.
    assert.match(await press('3'), /▶\s*3 blue/);

    const frame = await press('5');
    assert.match(frame, /▶\s*5 cyan/);
    assert.doesNotMatch(frame, /▶\s*3/);
    assert.equal(frame.match(/▶/g)?.length, 1, 'only one preset is marked');
  } finally {
    await setup.dispose();
  }
});
