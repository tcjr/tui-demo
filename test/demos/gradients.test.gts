import assert from 'node:assert/strict';
import test from 'node:test';
import { testRender } from 'opentui-ember/test-utils';
import GradientsDemo from '../../src/demos/gradients.gts';

test('renders the hero gradient showcase and preset gallery', async () => {
  const setup = await testRender(GradientsDemo, { width: 100, height: 30 });

  try {
    await setup.renderOnce();
    const frame = setup.captureCharFrame();
    assert.match(frame, /Gradients/);
    assert.match(frame, /Single <Gradient> Subtree/);
    assert.match(frame, /Built-in Presets \(13\)/);
    assert.match(frame, /▶\s*vice/);
  } finally {
    await setup.dispose();
  }
});

test('keyboard controls switch preset, angle, and animation state', async () => {
  const setup = await testRender(GradientsDemo, { width: 100, height: 30 });

  try {
    const press = async (key: string) => {
      setup.mockInput.pressKey(key);
      await setup.settled();
      await setup.renderOnce();
      return setup.captureCharFrame();
    };

    await setup.renderOnce();
    let frame = setup.captureCharFrame();
    assert.match(frame, /preset \(vice\)/);
    assert.match(frame, /angle \(0° horizontal\)/);
    assert.match(frame, /motion \(on\)/);

    frame = await press('l');
    assert.match(frame, /preset \(passion\)/);
    assert.match(frame, /▶\s*passion/);

    frame = await press('h');
    assert.match(frame, /preset \(vice\)/);

    frame = await press('a');
    assert.match(frame, /angle \(45° diagonal\)/);

    frame = await press(' ');
    assert.match(frame, /motion \(off\)/);
  } finally {
    await setup.dispose();
  }
});
