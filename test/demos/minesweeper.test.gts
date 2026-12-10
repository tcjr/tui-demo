import assert from 'node:assert/strict';
import test from 'node:test';
import Component from '@glimmer/component';
import { testRender } from 'opentui-ember/test-utils';
import MinesweeperDemo from '../../src/demos/minesweeper.gts';

async function renderBoard(options?: {
  rows?: number;
  cols?: number;
  mineCount?: number;
  minePositions?: readonly (readonly [number, number])[];
}) {
  class Host extends Component {
    rows = options?.rows;
    cols = options?.cols;
    mineCount = options?.mineCount;
    minePositions = options?.minePositions;

    <template>
      <MinesweeperDemo
        @rows={{this.rows}}
        @cols={{this.cols}}
        @mineCount={{this.mineCount}}
        @minePositions={{this.minePositions}}
      />
    </template>
  }

  const setup = await testRender(Host, { width: 80, height: 24 });

  const frame = async () => {
    await setup.settled();
    await setup.renderOnce();
    return setup.captureCharFrame();
  };

  const pressKey = async (key: string) => {
    setup.mockInput.pressKey(key);
    return frame();
  };

  const pressArrow = async (direction: 'up' | 'down' | 'left' | 'right') => {
    setup.mockInput.pressArrow(direction);
    return frame();
  };

  return { setup, frame, pressKey, pressArrow };
}

function boardRows(frame: string): string[] {
  return frame
    .split('\n')
    .filter((line) => line.includes('│'))
    .map((line) => line.slice(line.indexOf('│') + 1, line.lastIndexOf('│')));
}

test('renders the default 9x9 board with header, status, and controls', async () => {
  const setup = await testRender(MinesweeperDemo, { width: 80, height: 24 });

  try {
    await setup.renderOnce();
    const frame = setup.captureCharFrame();
    assert.match(frame, /Minesweeper · 9×9 · 10 mines/);
    assert.match(frame, /Mines: 10 · Playing/);
    assert.match(frame, /↑↓←→\/hjkl\/wasd move/);

    const rows = boardRows(frame);
    assert.equal(rows.length, 9);
    assert.ok(rows[0]!.startsWith('[·]'), 'cursor starts at (0, 0)');
  } finally {
    await setup.dispose();
  }
});

test('navigates the grid with arrows, hjkl, and wasd and clamps at edges', async () => {
  const { setup, frame, pressKey, pressArrow } = await renderBoard({
    rows: 3,
    cols: 3,
    minePositions: [[2, 2]],
  });

  try {
    await frame();

    // Moving past top/left edge clamps at (0, 0)
    await pressArrow('up');
    let rows = boardRows(await pressArrow('left'));
    assert.equal(rows[0], '[·] ·  · ');

    // Arrow right + down -> (1, 1)
    await pressArrow('right');
    rows = boardRows(await pressArrow('down'));
    assert.equal(rows[1], ' · [·] · ');

    // Vim keys: l (right), j (down) -> (2, 2)
    await pressKey('l');
    rows = boardRows(await pressKey('j'));
    assert.equal(rows[2], ' ·  · [·]');

    // Past bottom/right edge clamps at (2, 2)
    await pressKey('s');
    rows = boardRows(await pressKey('d'));
    assert.equal(rows[2], ' ·  · [·]');

    // WASD keys: w (up), a (left) -> (1, 1)
    await pressKey('w');
    rows = boardRows(await pressKey('a'));
    assert.equal(rows[1], ' · [·] · ');

    // Vim keys: k (up), h (left) -> (0, 0)
    await pressKey('k');
    rows = boardRows(await pressKey('h'));
    assert.equal(rows[0], '[·] ·  · ');
  } finally {
    await setup.dispose();
  }
});

test('flags and unflags cells and blocks revealing flagged cells', async () => {
  const { setup, frame, pressKey } = await renderBoard({
    rows: 3,
    cols: 3,
    minePositions: [[2, 2]],
  });

  try {
    let output = await frame();
    assert.match(output, /Mines: 1 · Playing/);

    // Flag (0, 0)
    output = await pressKey('f');
    assert.match(output, /Mines: 0 · Playing/);
    assert.equal(boardRows(output)[0], '[⚑] ·  · ');

    // Space on a flagged cell does not reveal it
    output = await pressKey(' ');
    assert.equal(boardRows(output)[0], '[⚑] ·  · ');

    // Unflag restores hidden state and mine counter
    output = await pressKey('f');
    assert.match(output, /Mines: 1 · Playing/);
    assert.equal(boardRows(output)[0], '[·] ·  · ');
  } finally {
    await setup.dispose();
  }
});

test('flood-fills empty regions and wins when all safe cells are revealed', async () => {
  // 3x3 board with one mine at (2, 2):
  //   0 0 0
  //   0 1 1
  //   0 1 *
  // Revealing (0, 0) flood-fills all 8 safe cells at once and wins!
  const { setup, frame, pressKey } = await renderBoard({
    rows: 3,
    cols: 3,
    minePositions: [[2, 2]],
  });

  try {
    await frame();
    const output = await pressKey(' ');
    assert.match(output, /Mines: 0 · You win!/);

    const rows = boardRows(output);
    assert.equal(rows[0], '[ ]      ');
    assert.equal(rows[1], '    1  1 ');
    assert.equal(rows[2], '    1  ⚑ ');
  } finally {
    await setup.dispose();
  }
});

test('loses when revealing a mine, shows all mines, and restarts with r', async () => {
  const { setup, frame, pressKey, pressArrow } = await renderBoard({
    rows: 3,
    cols: 3,
    minePositions: [
      [0, 1],
      [2, 2],
    ],
  });

  try {
    await frame();

    // Move right to mine at (0, 1) and reveal with Enter
    await pressArrow('right');
    setup.mockInput.pressEnter();
    let output = await frame();
    assert.match(output, /Game over/);

    const lostRows = boardRows(output);
    assert.equal(lostRows[0], ' · [*] · ');
    assert.equal(lostRows[2], ' ·  ·  * ');

    // Further flag/reveal inputs are ignored after game over
    await pressArrow('left');
    output = await pressKey('f');
    assert.equal(boardRows(output)[0], '[·] *  · ');

    // Pressing r resets the board
    output = await pressKey('r');
    assert.match(output, /Mines: 2 · Playing/);
    assert.equal(boardRows(output)[0], '[·] ·  · ');
  } finally {
    await setup.dispose();
  }
});

test('first reveal is always safe on a random board', async () => {
  // 2x2 with 3 mines leaves only 1 safe cell — wherever we reveal first!
  const { setup, frame, pressKey } = await renderBoard({
    rows: 2,
    cols: 2,
    mineCount: 3,
  });

  try {
    await frame();
    const output = await pressKey(' ');
    assert.match(output, /Mines: 0 · You win!/);
    assert.equal(boardRows(output)[0], '[3] ⚑ ');
    assert.equal(boardRows(output)[1], ' ⚑  ⚑ ');
  } finally {
    await setup.dispose();
  }
});
