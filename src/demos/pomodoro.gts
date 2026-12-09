import type Owner from '@ember/owner';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import type { KeyEvent } from '@opentui/core';
import { measureText } from '@opentui/core';
import {
  AsciiFont,
  B,
  Box,
  Span,
  Text,
  onAnimationTick,
  useKeyboard,
} from 'opentui-ember';

export const CLOCK_FONT = 'huge' as const;

/** Width of the `MM:SS` clock in the `huge` font (tabular digits: always 60 cols). */
const CLOCK_WIDTH = measureText({ text: '00:00', font: CLOCK_FONT }).width;

/** Formats milliseconds as MM:SS, rounding up so 25:00 shows at the start. */
export function formatClock(ms: number): string {
  const total = Math.max(0, Math.ceil(ms / 1000));
  const mm = String(Math.floor(total / 60)).padStart(2, '0');
  const ss = String(total % 60).padStart(2, '0');
  return `${mm}:${ss}`;
}

const PARTIAL_BLOCKS = ['', '▏', '▎', '▍', '▌', '▋', '▊', '▉'];

/**
 * A fixed-width progress bar with 1/8-cell resolution. Returns the filled part
 * (whole blocks plus at most one partial block) and the empty remainder, which
 * always add up to `width` cells.
 */
export function progressBar(
  fraction: number,
  width: number,
): { filled: string; empty: string } {
  const eighths = Math.round(Math.min(1, Math.max(0, fraction)) * width * 8);
  const whole = Math.floor(eighths / 8);
  const partial = PARTIAL_BLOCKS[eighths % 8]!;
  const filled = '█'.repeat(whole) + partial;
  return { filled, empty: ' '.repeat(width - whole - (partial ? 1 : 0)) };
}

type PhaseId = 'focus' | 'short' | 'long';

interface Phase {
  id: PhaseId;
  label: string;
  color: string;
  /** Two-tone `[outline, fill]` palette for the `huge` ASCII font. */
  fontColors: [string, string];
}

const PHASES: Record<PhaseId, Phase> = {
  focus: {
    id: 'focus',
    label: 'FOCUS',
    color: '#f87171',
    fontColors: ['#f87171', '#fca5a5'],
  },
  short: {
    id: 'short',
    label: 'SHORT BREAK',
    color: '#4ade80',
    fontColors: ['#4ade80', '#86efac'],
  },
  long: {
    id: 'long',
    label: 'LONG BREAK',
    color: '#38bdf8',
    fontColors: ['#38bdf8', '#7dd3fc'],
  },
};

const MINUTE = 60_000;
const FAST_SPEED = 60;
const TICK_FPS = 10;
const TRACK_COLOR = '#1e293b';
const DIM_COLOR = '#64748b';
const DIM_FONT_COLORS: [string, string] = [DIM_COLOR, '#475569'];

interface PomodoroSignature {
  Args: {
    /** Focus interval in ms. Defaults to 25 minutes. */
    focusMs?: number;
    /** Short break in ms. Defaults to 5 minutes. */
    shortBreakMs?: number;
    /** Long break in ms. Defaults to 15 minutes. */
    longBreakMs?: number;
    /** Focus sessions per round; a long break follows each round. Defaults to 4. */
    sessionsPerRound?: number;
  };
}

export default class PomodoroDemo extends Component<PomodoroSignature> {
  @tracked phaseId: PhaseId = 'focus';
  @tracked elapsedMs = 0;
  @tracked running = true;
  @tracked fast = false;
  @tracked completedFocus = 0;
  @tracked totalFocusMs = 0;
  /** Wall-clock time spent paused, used to blink the clock. */
  @tracked pausedMs = 0;

  constructor(owner: Owner, args: PomodoroSignature['Args']) {
    super(owner, args);

    // The renderer's animation clock hands us the real time since the last
    // tick, so the countdown stays accurate even if frames are late.
    onAnimationTick(this, TICK_FPS, (deltaTime) => this.tick(deltaTime));

    useKeyboard(this, this.handleKey);
  }

  tick(deltaTime: number) {
    if (!this.running) {
      this.pausedMs += deltaTime;
      return;
    }

    let step = deltaTime * (this.fast ? FAST_SPEED : 1);
    // A big step (fast mode, or a stalled frame) can cross several phases.
    while (step > 0) {
      const left = this.duration - this.elapsedMs;
      const used = Math.min(step, left);
      this.elapsedMs += used;
      if (this.phaseId === 'focus') this.totalFocusMs += used;
      step -= used;
      if (this.elapsedMs >= this.duration) this.advancePhase();
    }
  }

  advancePhase() {
    if (this.phaseId === 'focus') {
      this.completedFocus++;
      this.phaseId =
        this.completedFocus % this.sessionsPerRound === 0 ? 'long' : 'short';
    } else {
      this.phaseId = 'focus';
    }
    this.elapsedMs = 0;
  }

  handleKey = (key: KeyEvent) => {
    if (key.ctrl || key.meta) return;

    switch (key.name) {
      case 'space':
        this.running = !this.running;
        this.pausedMs = 0;
        break;
      case 'r':
        if (key.shift) {
          this.phaseId = 'focus';
          this.completedFocus = 0;
          this.totalFocusMs = 0;
        }
        this.elapsedMs = 0;
        this.running = false;
        this.pausedMs = 0;
        break;
      case 'n':
        this.advancePhase();
        break;
      case 'f':
        this.fast = !this.fast;
        break;
    }
  };

  get sessionsPerRound() {
    return Math.max(1, this.args.sessionsPerRound ?? 4);
  }

  get phase(): Phase {
    return PHASES[this.phaseId];
  }

  get duration(): number {
    const { focusMs, shortBreakMs, longBreakMs } = this.args;
    switch (this.phaseId) {
      case 'focus':
        return focusMs ?? 25 * MINUTE;
      case 'short':
        return shortBreakMs ?? 5 * MINUTE;
      case 'long':
        return longBreakMs ?? 15 * MINUTE;
    }
  }

  get remainingMs() {
    return this.duration - this.elapsedMs;
  }

  get clock() {
    return formatClock(this.remainingMs);
  }

  /** Width of the `huge` clock, so the header, bar, and stats line up with it. */
  get width() {
    return CLOCK_WIDTH;
  }

  get elapsedLabel() {
    return `elapsed ${formatClock(this.elapsedMs)}`;
  }

  get fraction() {
    return this.elapsedMs / this.duration;
  }

  get percent() {
    return `${String(Math.floor(this.fraction * 100)).padStart(3)}%`;
  }

  /** Width remaining for the inline progress bar between elapsed time and percent. */
  get barWidth() {
    return Math.max(
      1,
      this.width - this.elapsedLabel.length - this.percent.length - 4,
    );
  }

  get bar() {
    return progressBar(this.fraction, this.barWidth);
  }

  /** While paused, the clock blinks between the phase palette and dim gray. */
  get clockColors(): [string, string] {
    if (this.running) return this.phase.fontColors;
    return Math.floor(this.pausedMs / 500) % 2 === 0
      ? this.phase.fontColors
      : DIM_FONT_COLORS;
  }

  get status() {
    if (!this.running) return 'PAUSED ';
    return this.fast ? `RUN ×${FAST_SPEED}` : 'RUNNING';
  }

  /** The focus session in the current round: 1-based, counting the one underway. */
  get sessionNumber() {
    const done = this.completedFocus % this.sessionsPerRound;
    // During a long break the whole round is done.
    if (this.phaseId === 'long') return this.sessionsPerRound;
    return this.phaseId === 'focus' ? done + 1 : done;
  }

  /** One dot per session in the round: done, in progress, or still to come. */
  get dots() {
    const doneInRound =
      this.phaseId === 'long'
        ? this.sessionsPerRound
        : this.completedFocus % this.sessionsPerRound;
    return Array.from({ length: this.sessionsPerRound }, (_, i) => {
      if (i < doneInRound) return { char: '●', color: PHASES.focus.color };
      if (i === doneInRound && this.phaseId === 'focus') {
        return { char: '◐', color: PHASES.focus.color };
      }
      return { char: '○', color: DIM_COLOR };
    });
  }

  get round() {
    return Math.floor(this.completedFocus / this.sessionsPerRound) + 1;
  }

  get focusTime() {
    const minutes = Math.floor(this.totalFocusMs / MINUTE);
    return `${Math.floor(minutes / 60)}h ${String(minutes % 60).padStart(2, '0')}m`;
  }

  <template>
    <Box
      @style={{hash
        flexDirection="column"
        width="100%"
        height="100%"
        justifyContent="center"
        alignItems="center"
        gap=1
      }}
    >
      <Box
        @border={{true}}
        @borderStyle="rounded"
        @borderColor={{this.phase.color}}
        @title=" Pomodoro "
        @titleAlignment="center"
        @style={{hash
          flexDirection="column"
          alignItems="center"
          paddingX=2
          paddingY=0
          gap=1
        }}
      >
        <Box
          @style={{hash
            flexDirection="row"
            justifyContent="space-between"
            width=this.width
          }}
        >
          <Text @fg={{this.phase.color}}><B>{{this.phase.label}}</B></Text>
          <Text @fg={{if this.running "#e2e8f0" DIM_COLOR}}>
            {{this.status}}
          </Text>
        </Box>

        <AsciiFont
          @text={{this.clock}}
          @font={{CLOCK_FONT}}
          @color={{this.clockColors}}
        />

        <Box
          @style={{hash
            flexDirection="row"
            justifyContent="space-between"
            width=this.width
          }}
        >
          <Text @fg={{DIM_COLOR}}>{{this.elapsedLabel}}</Text>
          {{! prettier-ignore }}
          <Text @bg={{TRACK_COLOR}} @wrapMode="none"><Span @fg={{this.phase.color}}>{{this.bar.filled}}</Span>{{this.bar.empty}}</Text>
          <Text @fg={{DIM_COLOR}}>{{this.percent}}</Text>
        </Box>

        <Box
          @style={{hash
            flexDirection="row"
            justifyContent="space-between"
            width=this.width
          }}
        >
          {{! prettier-ignore }}
          <Text>{{#each this.dots as |dot|}}<Span @fg={{dot.color}}>{{dot.char}} </Span>{{/each}}<Span @fg={{DIM_COLOR}}>session {{this.sessionNumber}}/{{this.sessionsPerRound}} · round {{this.round}}</Span></Text>
          {{! prettier-ignore }}
          <Text @fg={{DIM_COLOR}}>completed <Span @fg="#e2e8f0">{{this.completedFocus}}</Span> · focused <Span @fg="#e2e8f0">{{this.focusTime}}</Span></Text>
        </Box>
      </Box>

      {{! prettier-ignore }}
      <Text @fg={{DIM_COLOR}}><Span @fg="#94a3b8">space</Span> pause/resume · <Span @fg="#94a3b8">r</Span> reset · <Span @fg="#94a3b8">R</Span> reset all · <Span @fg="#94a3b8">n</Span> next · <Span @fg="#94a3b8">f</Span> fast ×{{FAST_SPEED}}</Text>
    </Box>
  </template>
}
