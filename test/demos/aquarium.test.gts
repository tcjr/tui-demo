import assert from 'node:assert/strict';
import test from 'node:test';
import { testRender } from 'opentui-ember/test-utils';
import AquariumDemo from '../../src/demos/aquarium.gts';

function parseFishCount(frame: string): number {
  const match = frame.match(/Aquarium\s+·\s+(\d+)\s+fish/);
  assert.ok(match, `expected fish count in HUD, got:\n${frame}`);
  return Number(match[1]);
}

test('renders the virtual aquarium HUD and tank', async () => {
  const setup = await testRender(AquariumDemo, { width: 90, height: 24 });

  try {
    await setup.renderOnce();
    const frame = setup.captureCharFrame();
    assert.match(frame, /Aquarium/);
    assert.match(frame, /a\/\+ add/);
    assert.match(frame, /d\/- rm/);
    const count = parseFishCount(frame);
    assert.ok(count >= 4, `expected initial school of fish, got ${count}`);
    // Surface waves and sandy seabed appear in the tank.
    assert.match(frame, /[~≈∼]/);
    assert.match(frame, /[░▒]/);
  } finally {
    await setup.dispose();
  }
});

test('keyboard bindings add/remove fish, pause, clear, restock, and toggle HUD', async () => {
  const setup = await testRender(AquariumDemo, { width: 90, height: 24 });

  try {
    const press = async (key: string) => {
      setup.mockInput.pressKey(key);
      await setup.settled();
      await setup.renderOnce();
      return setup.captureCharFrame();
    };

    await setup.renderOnce();
    const initialCount = parseFishCount(setup.captureCharFrame());

    let frame = await press('a');
    assert.equal(parseFishCount(frame), initialCount + 1);

    frame = await press('+');
    assert.equal(parseFishCount(frame), initialCount + 2);

    frame = await press('d');
    assert.equal(parseFishCount(frame), initialCount + 1);

    frame = await press('-');
    assert.equal(parseFishCount(frame), initialCount);

    frame = await press(' ');
    assert.match(frame, /paused/);

    frame = await press(' ');
    assert.doesNotMatch(frame, /paused/);

    frame = await press('c');
    assert.equal(parseFishCount(frame), 0);

    // Removing when empty stays cleanly at 0.
    frame = await press('-');
    assert.equal(parseFishCount(frame), 0);

    frame = await press('r');
    assert.ok(parseFishCount(frame) >= 4, 'restock repopulates the tank');

    // Toggle HUD off and back on.
    frame = await press('h');
    assert.doesNotMatch(frame, /a\/\+ add/);

    frame = await press('h');
    assert.match(frame, /a\/\+ add/);
  } finally {
    await setup.dispose();
  }
});
