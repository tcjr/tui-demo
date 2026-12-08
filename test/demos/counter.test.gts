import assert from 'node:assert/strict';
import test from 'node:test';
import { testRender } from 'opentui-ember/test-utils';
import CounterApp from '../../src/demos/counter.gts';

test('renders initial count and updates on keyboard input', async () => {
  const setup = await testRender(CounterApp, { width: 48, height: 10 });

  try {
    await setup.renderOnce();
    assert.match(setup.captureCharFrame(), /OpenTUI \+ Ember \(Node \+ pnpm\)/);
    assert.match(setup.captureCharFrame(), /Count: 0/);

    setup.mockInput.pressKey('w');
    setup.mockInput.pressKey('w');
    await setup.settled();
    await setup.renderOnce();
    assert.match(setup.captureCharFrame(), /Count: 2/);
  } finally {
    setup.renderer.destroy();
    await setup.renderer.closed;
  }
});
