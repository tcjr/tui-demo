import { fn } from '@ember/helper';
import type Owner from '@ember/owner';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import type { BoxRenderable, KeyEvent, MouseEvent } from '@opentui/core';
import {
  B,
  Box,
  Span,
  Text,
  on,
  onKey,
  type OpenTUIComponentElement,
} from 'opentui-ember';
import DebugOverlay from '../components/debug-overlay.gts';

const DEFAULT_ROWS = 9;
const DEFAULT_COLS = 9;
const DEFAULT_MINES = 10;

type GameStatus = 'playing' | 'won' | 'lost';

const NUMBER_COLORS: Record<number, string> = {
  1: '#60a5fa',
  2: '#4ade80',
  3: '#f87171',
  4: '#818cf8',
  5: '#fb923c',
  6: '#2dd4bf',
  7: '#e2e8f0',
  8: '#94a3b8',
};

/**
 * Each cell tracks its own state so Glimmer only re-renders the tiles that
 * actually change when a cell is revealed or flagged.
 */
class Cell {
  readonly row: number;
  readonly col: number;
  @tracked hasMine = false;
  @tracked adjacentMines = 0;
  @tracked revealed = false;
  @tracked flagged = false;

  constructor(row: number, col: number) {
    this.row = row;
    this.col = col;
  }
}

interface MinesweeperCellSignature {
  Element: OpenTUIComponentElement<BoxRenderable>;
  Args: {
    cell: Cell;
    selected: boolean;
    lost: boolean;
    exploded: boolean;
  };
}

class MinesweeperCell extends Component<MinesweeperCellSignature> {
  get symbol(): string {
    const { cell, lost } = this.args;

    if (cell.revealed) {
      if (cell.hasMine) return '*';
      return cell.adjacentMines > 0 ? String(cell.adjacentMines) : ' ';
    }

    if (lost) {
      if (cell.flagged && !cell.hasMine) return '×';
      if (cell.hasMine && !cell.flagged) return '*';
    }

    if (cell.flagged) return '⚑';
    return '·';
  }

  get label(): string {
    return this.args.selected ? `[${this.symbol}]` : ` ${this.symbol} `;
  }

  get fg(): string {
    const { cell, selected, lost, exploded } = this.args;

    if (exploded) return '#ffffff';

    if (cell.revealed) {
      if (cell.hasMine) return '#f87171';
      return NUMBER_COLORS[cell.adjacentMines] ?? '#94a3b8';
    }

    if (lost) {
      if (cell.flagged && !cell.hasMine) return '#f87171';
      if (cell.hasMine && !cell.flagged) return '#f87171';
    }

    if (cell.flagged) return '#facc15';
    return selected ? '#e2e8f0' : '#64748b';
  }

  get bg(): string {
    const { cell, selected, exploded } = this.args;

    if (exploded) return '#dc2626';
    if (selected) return '#334155';
    return cell.revealed ? 'transparent' : '#1e293b';
  }

  <template>
    <Box @width={{3}} @height={{1}} @backgroundColor={{this.bg}} ...attributes>
      <Text @fg={{this.fg}} @whiteSpace="pre">{{this.label}}</Text>
    </Box>
  </template>
}

export interface MinesweeperDemoSignature {
  Args: {
    rows?: number;
    cols?: number;
    mineCount?: number;
    /** Optional fixed mine coordinates (`[row, col]`), useful for deterministic tests. */
    minePositions?: readonly (readonly [number, number])[];
  };
}

export default class MinesweeperDemo extends Component<MinesweeperDemoSignature> {
  @tracked grid: Cell[][] = [];
  @tracked cursorRow = 0;
  @tracked cursorCol = 0;
  @tracked status: GameStatus = 'playing';
  @tracked explodedCell: Cell | null = null;

  private minesPlaced = false;

  get rows(): number {
    return Math.max(2, this.args.rows ?? DEFAULT_ROWS);
  }

  get cols(): number {
    return Math.max(2, this.args.cols ?? DEFAULT_COLS);
  }

  get mineCount(): number {
    if (this.args.minePositions) {
      return this.args.minePositions.length;
    }
    const maxMines = this.rows * this.cols - 1;
    return Math.min(
      Math.max(1, this.args.mineCount ?? DEFAULT_MINES),
      maxMines,
    );
  }

  get allCells(): Cell[] {
    return this.grid.flat();
  }

  get selectedCell(): Cell | undefined {
    return this.grid[this.cursorRow]?.[this.cursorCol];
  }

  get minesRemaining(): number {
    const flagged = this.allCells.filter((cell) => cell.flagged).length;
    return this.mineCount - flagged;
  }

  get isLost(): boolean {
    return this.status === 'lost';
  }

  get statusText(): string {
    if (this.status === 'won') return 'You win!';
    if (this.status === 'lost') return 'Game over';
    return 'Playing';
  }

  get statusColor(): string {
    if (this.status === 'won') return '#4ade80';
    if (this.status === 'lost') return '#f87171';
    return '#94a3b8';
  }

  get boardBorderColor(): string {
    if (this.status === 'won') return '#4ade80';
    if (this.status === 'lost') return '#f87171';
    return '#475569';
  }

  constructor(owner: Owner, args: MinesweeperDemoSignature['Args']) {
    super(owner, args);
    this.reset();
  }

  isSelected = (cell: Cell): boolean =>
    cell.row === this.cursorRow && cell.col === this.cursorCol;

  isExploded = (cell: Cell): boolean => cell === this.explodedCell;

  reset = (): void => {
    const grid: Cell[][] = [];
    for (let r = 0; r < this.rows; r++) {
      const row: Cell[] = [];
      for (let c = 0; c < this.cols; c++) {
        row.push(new Cell(r, c));
      }
      grid.push(row);
    }

    this.grid = grid;
    this.cursorRow = 0;
    this.cursorCol = 0;
    this.status = 'playing';
    this.explodedCell = null;
    this.minesPlaced = false;

    if (this.args.minePositions) {
      for (const [r, c] of this.args.minePositions) {
        const cell = this.grid[r]?.[c];
        if (cell) cell.hasMine = true;
      }
      this.computeAdjacentCounts();
      this.minesPlaced = true;
    }
  };

  private neighborsOf(cell: Cell): Cell[] {
    const result: Cell[] = [];
    for (let dr = -1; dr <= 1; dr++) {
      for (let dc = -1; dc <= 1; dc++) {
        if (dr === 0 && dc === 0) continue;
        const neighbor = this.grid[cell.row + dr]?.[cell.col + dc];
        if (neighbor) result.push(neighbor);
      }
    }
    return result;
  }

  private placeMines(safeRow: number, safeCol: number): void {
    const candidates = this.allCells.filter(
      (cell) => cell.row !== safeRow || cell.col !== safeCol,
    );

    // Fisher-Yates shuffle for unbiased mine placement
    for (let i = candidates.length - 1; i > 0; i--) {
      const j = Math.floor(Math.random() * (i + 1));
      [candidates[i], candidates[j]] = [candidates[j]!, candidates[i]!];
    }

    for (let i = 0; i < this.mineCount; i++) {
      candidates[i]!.hasMine = true;
    }

    this.computeAdjacentCounts();
    this.minesPlaced = true;
  }

  private computeAdjacentCounts(): void {
    for (const cell of this.allCells) {
      cell.adjacentMines = this.neighborsOf(cell).filter(
        (neighbor) => neighbor.hasMine,
      ).length;
    }
  }

  private moveCursor(dRow: number, dCol: number): void {
    this.cursorRow = Math.max(
      0,
      Math.min(this.rows - 1, this.cursorRow + dRow),
    );
    this.cursorCol = Math.max(
      0,
      Math.min(this.cols - 1, this.cursorCol + dCol),
    );
  }

  private toggleFlag(cell: Cell | undefined): void {
    if (!cell || this.status !== 'playing' || cell.revealed) return;
    cell.flagged = !cell.flagged;
  }

  private revealCell(cell: Cell | undefined): void {
    if (!cell || this.status !== 'playing' || cell.revealed || cell.flagged) {
      return;
    }

    if (!this.minesPlaced) {
      this.placeMines(cell.row, cell.col);
    }

    if (cell.hasMine) {
      cell.revealed = true;
      this.explodedCell = cell;
      this.status = 'lost';
      return;
    }

    // Flood-fill empty regions iteratively
    const stack: Cell[] = [cell];
    while (stack.length > 0) {
      const current = stack.pop()!;
      if (current.revealed || current.flagged) continue;
      current.revealed = true;

      if (current.adjacentMines === 0) {
        for (const neighbor of this.neighborsOf(current)) {
          if (!neighbor.revealed && !neighbor.flagged) {
            stack.push(neighbor);
          }
        }
      }
    }

    const cleared = this.allCells.every((c) => c.hasMine || c.revealed);
    if (cleared) {
      for (const c of this.allCells) {
        if (c.hasMine) c.flagged = true;
      }
      this.status = 'won';
    }
  }

  handleKey = (key: KeyEvent): void => {
    if (key.ctrl || key.meta) return;

    switch (key.name) {
      case 'up':
      case 'k':
      case 'w':
        this.moveCursor(-1, 0);
        break;
      case 'down':
      case 'j':
      case 's':
        this.moveCursor(1, 0);
        break;
      case 'left':
      case 'h':
      case 'a':
        this.moveCursor(0, -1);
        break;
      case 'right':
      case 'l':
      case 'd':
        this.moveCursor(0, 1);
        break;
      case 'space':
      case 'return':
      case 'linefeed':
        this.revealCell(this.selectedCell);
        break;
      case 'f':
        this.toggleFlag(this.selectedCell);
        break;
      case 'r':
        this.reset();
        break;
    }
  };

  handleCellClick = (cell: Cell, event: MouseEvent): void => {
    this.cursorRow = cell.row;
    this.cursorCol = cell.col;

    if (event.button === 2) {
      this.toggleFlag(cell);
    } else if (event.button === 0) {
      this.revealCell(cell);
    }
  };

  <template>
    <DebugOverlay />
    <Box
      @flexDirection="column"
      @padding={{1}}
      @gap={{1}}
      @width="100%"
      {{onKey this.handleKey}}
    >
      <Text>
        <B>Minesweeper</B>
        <Span @fg="#94a3b8">·
          {{this.rows}}×{{this.cols}}
          ·
          {{this.mineCount}}
          mines</Span>
      </Text>

      <Text>
        <Span @fg="#facc15">Mines: {{this.minesRemaining}}</Span>
        <Span @fg="#475569">·</Span>
        <Span @fg={{this.statusColor}}><B>{{this.statusText}}</B></Span>
      </Text>

      <Box
        @border={{true}}
        @borderStyle="rounded"
        @borderColor={{this.boardBorderColor}}
        @flexDirection="column"
        @alignSelf="flex-start"
      >
        {{#each this.grid as |row|}}
          <Box @flexDirection="row">
            {{#each row as |cell|}}
              <MinesweeperCell
                @cell={{cell}}
                @selected={{this.isSelected cell}}
                @lost={{this.isLost}}
                @exploded={{this.isExploded cell}}
                {{on "mousedown" (fn this.handleCellClick cell)}}
              />
            {{/each}}
          </Box>
        {{/each}}
      </Box>

      <Text @fg="#94a3b8">
        <Span @fg="#38bdf8">↑↓←→/hjkl/wasd</Span>
        move ·
        <Span @fg="#38bdf8">space/enter</Span>
        reveal ·
        <Span @fg="#38bdf8">f</Span>
        flag ·
        <Span @fg="#38bdf8">r</Span>
        restart
      </Text>
    </Box>
  </template>
}
