import { fn } from '@ember/helper';
import type Owner from '@ember/owner';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import {
  RGBA,
  StyledText,
  parseColor,
  rgbToHex,
  type BoxRenderable,
  type KeyEvent,
  type MouseEvent,
  type TextChunk,
} from '@opentui/core';
import {
  B,
  Box,
  Span,
  Text,
  on,
  useKeyboard,
  type BoxProps,
  type OpenTUIComponentElement,
} from 'opentui-ember';

export interface HslColor {
  /** Hue in degrees [0, 360]. */
  h: number;
  /** Saturation percentage [0, 100]. */
  s: number;
  /** Lightness percentage [0, 100]. */
  l: number;
}

export type ColorChannel = 'h' | 's' | 'l';

const CHANNELS: readonly ColorChannel[] = ['h', 's', 'l'];

export const DEFAULT_SWATCHES: readonly string[] = [
  '#ef4444',
  '#f97316',
  '#facc15',
  '#22c55e',
  '#14b8a6',
  '#06b6d4',
  '#3b82f6',
  '#6366f1',
  '#a855f7',
  '#ec4899',
  '#ffffff',
  '#1e293b',
];

function clamp(value: number, min: number, max: number): number {
  return Math.max(min, Math.min(max, value));
}

function normalizeHex(color: string): string {
  return rgbToHex(parseColor(color)).toLowerCase();
}

/** Converts an RGB/hex color string into rounded HSL (`h: 0..360, s: 0..100, l: 0..100`). */
export function hexToHsl(color: string): HslColor {
  const rgba = parseColor(color);
  const r = rgba.r;
  const g = rgba.g;
  const b = rgba.b;

  const max = Math.max(r, g, b);
  const min = Math.min(r, g, b);
  const l = (max + min) / 2;

  if (max === min) {
    return { h: 0, s: 0, l: Math.round(l * 100) };
  }

  const d = max - min;
  const s = l > 0.5 ? d / (2 - max - min) : d / (max + min);

  let h = 0;
  if (max === r) {
    h = ((g - b) / d + (g < b ? 6 : 0)) / 6;
  } else if (max === g) {
    h = ((b - r) / d + 2) / 6;
  } else {
    h = ((r - g) / d + 4) / 6;
  }

  return {
    h: Math.round(h * 360) % 360,
    s: Math.round(s * 100),
    l: Math.round(l * 100),
  };
}

/** Converts HSL (`h: 0..360, s: 0..100, l: 0..100`) to an `RGBA`. */
export function hslToRgba(h: number, s: number, l: number): RGBA {
  const hue = (((h % 360) + 360) % 360) / 360;
  const sat = clamp(s, 0, 100) / 100;
  const light = clamp(l, 0, 100) / 100;

  if (sat === 0) {
    return RGBA.fromValues(light, light, light, 1);
  }

  const q = light < 0.5 ? light * (1 + sat) : light + sat - light * sat;
  const p = 2 * light - q;
  const hueToRgb = (t: number) => {
    let wrapped = t;
    if (wrapped < 0) wrapped += 1;
    if (wrapped > 1) wrapped -= 1;
    if (wrapped < 1 / 6) return p + (q - p) * 6 * wrapped;
    if (wrapped < 1 / 2) return q;
    if (wrapped < 2 / 3) return p + (q - p) * (2 / 3 - wrapped) * 6;
    return p;
  };

  return RGBA.fromValues(
    hueToRgb(hue + 1 / 3),
    hueToRgb(hue),
    hueToRgb(hue - 1 / 3),
    1,
  );
}

/** Converts HSL (`h: 0..360, s: 0..100, l: 0..100`) to a lowercase `#rrggbb` hex string. */
export function hslToHex(h: number, s: number, l: number): string {
  return rgbToHex(hslToRgba(h, s, l)).toLowerCase();
}

function buildSliderTrack(
  width: number,
  ratio: number,
  colorAt: (t: number) => RGBA,
): StyledText {
  const thumbIdx = Math.round(clamp(ratio, 0, 1) * Math.max(0, width - 1));
  const chunks: TextChunk[] = [];

  for (let i = 0; i < width; i++) {
    const t = width > 1 ? i / (width - 1) : 0;
    const cellColor = colorAt(t);
    if (i === thumbIdx) {
      const luminance =
        0.299 * cellColor.r + 0.587 * cellColor.g + 0.114 * cellColor.b;
      chunks.push({
        __isChunk: true,
        text: '◆',
        fg:
          luminance > 0.55
            ? RGBA.fromInts(15, 23, 42)
            : RGBA.fromInts(255, 255, 255),
        bg: cellColor,
      });
    } else {
      chunks.push({
        __isChunk: true,
        text: '━',
        fg: cellColor,
      });
    }
  }

  return new StyledText(chunks);
}

export interface ColorPickerSignature {
  Element: OpenTUIComponentElement<BoxRenderable>;
  Args: {
    /** Current color as a hex/CSS string (e.g. `"#ff0080"`). */
    value: string;
    /** Called with the new `#rrggbb` hex string whenever the user edits the color. */
    onChange?: (hex: string) => void;
    /** Optional heading shown beside the live preview swatch. */
    label?: string;
    /** Only a focused picker responds to keyboard navigation. Default `false`. */
    focused?: boolean;
    /** Width in terminal cells of each H/S/L track. Default `24`. */
    trackWidth?: number;
    /** Quick-pick color swatches. Pass `false` to hide the swatch row. */
    swatches?: readonly string[] | false;
    /** Style props forwarded to the root `<Box>`. */
    style?: BoxProps['style'];
  };
}

/**
 * Interactive HSL terminal color picker with gradient slider tracks,
 * live hex preview, quick-pick swatches, and keyboard + mouse controls.
 *
 * Keys (when `@focused`):
 * - `up`/`down` or `k`/`j`: choose H / S / L channel
 * - `left`/`right` or `h`/`l`: adjust active channel (hold Shift for larger steps)
 * - `home`/`end`: jump active channel to minimum / maximum
 *
 * Mouse: click or drag on any slider track, or click a quick-pick swatch.
 */
export default class ColorPicker extends Component<ColorPickerSignature> {
  @tracked activeChannel: ColorChannel = 'h';

  /**
   * Preserves H/S when sliding L to 0% or 100% (or S to 0%), where hex
   * round-tripping would otherwise collapse hue to 0.
   */
  @tracked private cachedEdit: { hex: string; hsl: HslColor } | null = null;

  constructor(owner: Owner, args: ColorPickerSignature['Args']) {
    super(owner, args);
    useKeyboard(this, this.handleKey);
  }

  get currentHex(): string {
    return normalizeHex(this.args.value);
  }

  get hsl(): HslColor {
    const hex = this.currentHex;
    if (this.cachedEdit && this.cachedEdit.hex === hex) {
      return this.cachedEdit.hsl;
    }
    return hexToHsl(hex);
  }

  get trackWidth(): number {
    return Math.max(8, this.args.trackWidth ?? 24);
  }

  get swatches(): readonly string[] {
    if (this.args.swatches === false) return [];
    return this.args.swatches ?? DEFAULT_SWATCHES;
  }

  get hueTrack(): StyledText {
    const { h } = this.hsl;
    return buildSliderTrack(this.trackWidth, h / 360, (t) =>
      hslToRgba(t * 360, 100, 50),
    );
  }

  get satTrack(): StyledText {
    const { h, s, l } = this.hsl;
    return buildSliderTrack(this.trackWidth, s / 100, (t) =>
      hslToRgba(h, t * 100, l),
    );
  }

  get lightTrack(): StyledText {
    const { h, s, l } = this.hsl;
    return buildSliderTrack(this.trackWidth, l / 100, (t) =>
      hslToRgba(h, s, t * 100),
    );
  }

  get hueDisplay(): string {
    return `${String(this.hsl.h).padStart(3, ' ')}°`;
  }

  get satDisplay(): string {
    return `${String(this.hsl.s).padStart(3, ' ')}%`;
  }

  get lightDisplay(): string {
    return `${String(this.hsl.l).padStart(3, ' ')}%`;
  }

  isChannelActive = (channel: ColorChannel): boolean =>
    Boolean(this.args.focused) && this.activeChannel === channel;

  isCurrentSwatch = (hex: string): boolean =>
    normalizeHex(hex) === this.currentHex;

  private commitHsl(next: HslColor): void {
    const normalized: HslColor = {
      h: clamp(Math.round(next.h), 0, 360),
      s: clamp(Math.round(next.s), 0, 100),
      l: clamp(Math.round(next.l), 0, 100),
    };
    const hex = hslToHex(normalized.h, normalized.s, normalized.l);
    this.cachedEdit = { hex, hsl: normalized };
    this.args.onChange?.(hex);
  }

  private adjustChannel(channel: ColorChannel, delta: number): void {
    const cur = this.hsl;
    if (channel === 'h') {
      const wrapped = (((cur.h + delta) % 360) + 360) % 360;
      this.commitHsl({ ...cur, h: wrapped });
    } else if (channel === 's') {
      this.commitHsl({ ...cur, s: clamp(cur.s + delta, 0, 100) });
    } else {
      this.commitHsl({ ...cur, l: clamp(cur.l + delta, 0, 100) });
    }
  }

  private setChannelRatio(channel: ColorChannel, ratio: number): void {
    const clamped = clamp(ratio, 0, 1);
    const cur = this.hsl;
    this.activeChannel = channel;
    if (channel === 'h') {
      this.commitHsl({ ...cur, h: Math.round(clamped * 359) });
    } else if (channel === 's') {
      this.commitHsl({ ...cur, s: Math.round(clamped * 100) });
    } else {
      this.commitHsl({ ...cur, l: Math.round(clamped * 100) });
    }
  }

  handleKey = (key: KeyEvent): void => {
    if (!this.args.focused || key.ctrl || key.meta) return;

    const idx = CHANNELS.indexOf(this.activeChannel);

    if (key.name === 'up' || key.name === 'k') {
      this.activeChannel =
        CHANNELS[(idx - 1 + CHANNELS.length) % CHANNELS.length]!;
      return;
    }
    if (key.name === 'down' || key.name === 'j') {
      this.activeChannel = CHANNELS[(idx + 1) % CHANNELS.length]!;
      return;
    }

    const isHue = this.activeChannel === 'h';
    const step = key.shift ? (isHue ? 30 : 20) : 5;

    if (key.name === 'left' || key.name === 'h') {
      this.adjustChannel(this.activeChannel, -step);
    } else if (key.name === 'right' || key.name === 'l') {
      this.adjustChannel(this.activeChannel, step);
    } else if (key.name === 'home') {
      this.setChannelRatio(this.activeChannel, 0);
    } else if (key.name === 'end') {
      this.setChannelRatio(this.activeChannel, 1);
    }
  };

  handleTrackPointer = (channel: ColorChannel, event: MouseEvent): void => {
    const target = event.currentTarget ?? event.target;
    if (!target) return;
    const width = Math.max(1, target.width);
    const ratio = width > 1 ? (event.x - target.x) / (width - 1) : 0;
    this.setChannelRatio(channel, ratio);
  };

  handleSelectSwatch = (hex: string): void => {
    const normalized = normalizeHex(hex);
    this.cachedEdit = { hex: normalized, hsl: hexToHsl(normalized) };
    this.args.onChange?.(normalized);
  };

  <template>
    <Box
      @border={{true}}
      @borderStyle="rounded"
      @borderColor={{if @focused "#38bdf8" "#475569"}}
      @style={{@style}}
      @flexDirection="column"
      @paddingX={{1}}
      ...attributes
    >
      <Box @flexDirection="row" @justifyContent="space-between" @gap={{2}}>
        <Text>
          {{#if @label}}
            <B>{{@label}}</B>
            <Span @fg="#64748b">·</Span>
          {{/if}}
          <Span @fg={{this.currentHex}}>████</Span>
          <B>{{this.currentHex}}</B>
        </Text>
        {{#if @focused}}
          <Text @fg="#38bdf8">↑↓ H/S/L · ←→ adjust</Text>
        {{/if}}
      </Box>

      <Box @flexDirection="row" @gap={{1}}>
        <Text
          @fg={{if (this.isChannelActive "h") "#38bdf8" "#94a3b8"}}
          @whiteSpace="pre"
        >{{if (this.isChannelActive "h") "▶" " "}}H</Text>
        <Box
          @width={{this.trackWidth}}
          @height={{1}}
          {{on "mousedown" (fn this.handleTrackPointer "h")}}
          {{on "mousedrag" (fn this.handleTrackPointer "h")}}
        >
          <Text @content={{this.hueTrack}} />
        </Box>
        <Text @fg="#cbd5e1" @whiteSpace="pre">{{this.hueDisplay}}</Text>
      </Box>

      <Box @flexDirection="row" @gap={{1}}>
        <Text
          @fg={{if (this.isChannelActive "s") "#38bdf8" "#94a3b8"}}
          @whiteSpace="pre"
        >{{if (this.isChannelActive "s") "▶" " "}}S</Text>
        <Box
          @width={{this.trackWidth}}
          @height={{1}}
          {{on "mousedown" (fn this.handleTrackPointer "s")}}
          {{on "mousedrag" (fn this.handleTrackPointer "s")}}
        >
          <Text @content={{this.satTrack}} />
        </Box>
        <Text @fg="#cbd5e1" @whiteSpace="pre">{{this.satDisplay}}</Text>
      </Box>

      <Box @flexDirection="row" @gap={{1}}>
        <Text
          @fg={{if (this.isChannelActive "l") "#38bdf8" "#94a3b8"}}
          @whiteSpace="pre"
        >{{if (this.isChannelActive "l") "▶" " "}}L</Text>
        <Box
          @width={{this.trackWidth}}
          @height={{1}}
          {{on "mousedown" (fn this.handleTrackPointer "l")}}
          {{on "mousedrag" (fn this.handleTrackPointer "l")}}
        >
          <Text @content={{this.lightTrack}} />
        </Box>
        <Text @fg="#cbd5e1" @whiteSpace="pre">{{this.lightDisplay}}</Text>
      </Box>

      {{#if this.swatches.length}}
        <Box @flexDirection="row" @gap={{1}} @marginTop={{1}}>
          {{#each this.swatches as |swatch|}}
            <Box {{on "mousedown" (fn this.handleSelectSwatch swatch)}}>
              <Text @fg={{swatch}}>
                {{if (this.isCurrentSwatch swatch) "▓▓" "██"}}
              </Text>
            </Box>
          {{/each}}
        </Box>
      {{/if}}
    </Box>
  </template>
}
