import assert from 'node:assert/strict';
import test from 'node:test';
import { testRender } from 'opentui-ember/test-utils';
import ColorPickerDemo from '../../src/demos/color-picker.gts';

test('renders the picker and a preview that follows it', async () => {
  const setup = await testRender(ColorPickerDemo, { width: 80, height: 24 });

  try {
    await setup.renderOnce();
    let frame = setup.captureCharFrame();
    assert.match(frame, /Color Picker/);
    assert.match(frame, /Selected: #38bdf8/);

    // The demo's picker is focused, so keys edit the color (hue +30°).
    setup.mockInput.pressArrow('right', { shift: true });
    await setup.settled();
    await setup.renderOnce();
    frame = setup.captureCharFrame();
    assert.doesNotMatch(frame, /#38bdf8/);
    const [, picked] = frame.match(/Selected: (#[0-9a-f]{6})/) ?? [];
    assert.ok(picked, 'the preview shows a hex color');
    assert.equal(
      frame.split(picked).length - 1,
      2,
      'the picker and the preview show the same color',
    );
  } finally {
    await setup.dispose();
  }
});
