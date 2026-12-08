import assert from 'node:assert/strict';
import test from 'node:test';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { testRender } from 'opentui-ember/test-utils';
import DebugOverlay from '../../src/components/debug-overlay.gts';

/** Lets a test remove the overlay while the renderer stays alive. */
class State {
  @tracked show = true;
}

async function renderOverlay(state = new State()) {
  class Host extends Component {
    state = state;

    <template>
      {{#if this.state.show}}
        <DebugOverlay />
      {{/if}}
    </template>
  }

  const setup = await testRender(Host, { width: 40, height: 10 });
  const press = async (key: string) => {
    setup.mockInput.pressKey(key);
    await setup.settled();
    await setup.renderOnce();
  };
  await setup.renderOnce();
  return { setup, press, state };
}

test('` and " toggle the console', async () => {
  const { setup, press } = await renderOverlay();
  try {
    assert.equal(setup.renderer.console.visible, false);

    await press('`');
    assert.equal(setup.renderer.console.visible, true);

    await press('`');
    assert.equal(setup.renderer.console.visible, false);

    await press('"');
    assert.equal(setup.renderer.console.visible, true);
  } finally {
    await setup.dispose();
  }
});

test('. toggles the debug overlay', async () => {
  const { setup, press } = await renderOverlay();
  try {
    assert.equal(Boolean(setup.renderer.debugOverlay.enabled), false);

    await press('.');
    assert.equal(Boolean(setup.renderer.debugOverlay.enabled), true);

    await press('.');
    assert.equal(Boolean(setup.renderer.debugOverlay.enabled), false);
  } finally {
    await setup.dispose();
  }
});

test('other keys do nothing', async () => {
  const { setup, press } = await renderOverlay();
  try {
    await press('a');
    await press('RETURN');
    assert.equal(setup.renderer.console.visible, false);
    assert.equal(Boolean(setup.renderer.debugOverlay.enabled), false);
  } finally {
    await setup.dispose();
  }
});

test('removing it hides the console and the overlay and stops listening', async () => {
  const { setup, press, state } = await renderOverlay();
  try {
    await press('`');
    await press('.');
    assert.equal(setup.renderer.console.visible, true);
    assert.equal(Boolean(setup.renderer.debugOverlay.enabled), true);

    state.show = false;
    await setup.settled();
    await setup.renderOnce();
    assert.equal(setup.renderer.console.visible, false);
    assert.equal(Boolean(setup.renderer.debugOverlay.enabled), false);

    await press('`');
    await press('.');
    assert.equal(setup.renderer.console.visible, false, 'keys are ignored');
    assert.equal(Boolean(setup.renderer.debugOverlay.enabled), false);
  } finally {
    await setup.dispose();
  }
});
