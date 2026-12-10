import assert from 'node:assert/strict';
import test from 'node:test';
import { MouseButtons } from '@opentui/core/testing';
import { testRender } from 'opentui-ember/test-utils';
import SplitPaneDemo from '../../src/demos/split-pane.gts';

test('renders the split pane workspace with explorer, editor, and inspector', async () => {
  const setup = await testRender(SplitPaneDemo, { width: 100, height: 28 });

  try {
    await setup.settled();
    await setup.renderOnce();

    const frame = setup.captureCharFrame();
    assert.match(frame, /Split Pane/);
    assert.match(frame, /Explorer/);
    assert.match(frame, /split-pane\.gts/);
    assert.match(frame, /Inspector/);
    assert.match(frame, /outer horizontal/);
  } finally {
    await setup.dispose();
  }
});

test('supports file selection (including live layout.json), focus cycling, resizing, and toggles', async () => {
  const setup = await testRender(SplitPaneDemo, { width: 100, height: 28 });

  try {
    const settleAndRender = async () => {
      await setup.settled();
      await setup.renderOnce();
      return setup.captureCharFrame();
    };

    let frame = await settleAndRender();
    const explorer = setup.renderer.root.findDescendantById('explorer')!;
    const editor = setup.renderer.root.findDescendantById('editor')!;
    assert.ok(explorer);
    assert.ok(editor);
    const initialExplorerWidth = explorer.width;
    assert.equal(initialExplorerWidth, 26);

    // Down arrow in Explorer selects layout.json and previews live captureLayout JSON.
    setup.mockInput.pressArrow('down');
    frame = await settleAndRender();
    assert.match(frame, /layout\.json/);
    assert.match(frame, /"paneId": "explorer"/);

    // ] grows the focused Explorer pane by 2 cells.
    setup.mockInput.pressKey(']');
    frame = await settleAndRender();
    assert.equal(explorer.width, initialExplorerWidth + 2);
    assert.match(frame, /Resized outer -> \[28,/);

    // Dragging the outer gutter resizes Explorer further.
    await setup.mockMouse.drag(
      explorer.x + explorer.width,
      explorer.y + 4,
      explorer.x + explorer.width + 4,
      explorer.y + 4,
      MouseButtons.LEFT,
    );
    frame = await settleAndRender();
    assert.equal(explorer.width, initialExplorerWidth + 6);

    // Tab moves focus to Editor, then Inspector.
    setup.mockInput.pressTab();
    frame = await settleAndRender();
    assert.match(frame, /focused:\s*editor/);

    setup.mockInput.pressTab();
    frame = await settleAndRender();
    assert.match(frame, /focused:\s*inspector/);

    // g toggles gutters, d flips direction, p hides inspector, r resets everything.
    setup.mockInput.pressKey('g');
    frame = await settleAndRender();
    assert.match(frame, /gutters \(off\)/);

    setup.mockInput.pressKey('d');
    frame = await settleAndRender();
    assert.match(frame, /d vertical/);

    setup.mockInput.pressKey('p');
    frame = await settleAndRender();
    assert.match(frame, /panel \(off\)/);
    assert.equal(
      setup.renderer.root.findDescendantById('inspector'),
      undefined,
    );

    setup.mockInput.pressKey('r');
    frame = await settleAndRender();
    assert.match(frame, /gutters \(on\)/);
    assert.match(frame, /d horizontal/);
    assert.match(frame, /panel \(on\)/);
    assert.ok(setup.renderer.root.findDescendantById('inspector'));
  } finally {
    await setup.dispose();
  }
});
