import { registerDestructor } from '@ember/destroyable';
import type Owner from '@ember/owner';
import Component from '@glimmer/component';
import {
  RGBA,
  parseColor,
  type BoxRenderable,
  type ColorInput,
  type OptimizedBuffer,
  type Renderable,
} from '@opentui/core';
import {
  Box,
  onAnimationTick,
  useRenderer,
  type AnimationTickHandle,
  type BoxProps,
  type OpenTUIComponentElement,
} from 'opentui-ember';

/**
 * Built-in gradient presets matching `gradient-string` / `ember-tui`'s `<Gradient>`.
 */
export const GRADIENT_PRESETS = {
  cristal: ['#bdfff3', '#4ac29a'],
  teen: ['#77a1d3', '#79cbca', '#e684ae'],
  mind: ['#473b7b', '#3584a7', '#30d2be'],
  morning: ['#ff5f6d', '#ffc371'],
  vice: ['#5ee7df', '#b490ca'],
  passion: ['#f43b47', '#453a94'],
  fruit: ['#ff4e50', '#f9d423'],
  instagram: ['#833ab4', '#fd1d1d', '#fcb045'],
  atlas: ['#feac5e', '#c779d0', '#4bc0c8'],
  retro: [
    '#3f51b1',
    '#5a55ae',
    '#7b5fac',
    '#8f6aae',
    '#a86aa4',
    '#cc6b8e',
    '#f18271',
    '#f3a469',
    '#f7c978',
  ],
  summer: ['#fdbb2d', '#22c1c3'],
  pastel: ['#74ebd5', '#74ecd5', '#acb6e5'],
  rainbow: [
    '#ff0000',
    '#ff8000',
    '#ffff00',
    '#00ff00',
    '#00ffff',
    '#0080ff',
    '#8000ff',
  ],
} as const;

export type GradientName = keyof typeof GRADIENT_PRESETS;

export const GRADIENT_NAMES = Object.keys(GRADIENT_PRESETS) as GradientName[];

/**
 * Interpolates a color at normalized position `t` across `stops`.
 * When `cyclic` is true, `t` wraps smoothly back from the last stop to the first
 * so animated gradients loop without a hard seam.
 */
export function interpolateGradient(
  stops: readonly RGBA[],
  t: number,
  cyclic = false,
): readonly [number, number, number] {
  if (stops.length === 0) return [255, 255, 255];
  if (stops.length === 1) {
    const [r, g, b] = stops[0]!.toInts();
    return [r, g, b];
  }

  let a: RGBA;
  let b: RGBA;
  let localT: number;

  if (cyclic) {
    const wrapped = ((t % 1) + 1) % 1;
    const scaled = wrapped * stops.length;
    const idx = Math.floor(scaled) % stops.length;
    localT = scaled - Math.floor(scaled);
    a = stops[idx]!;
    b = stops[(idx + 1) % stops.length]!;
  } else {
    const clamped = Math.max(0, Math.min(1, t));
    const scaled = clamped * (stops.length - 1);
    const idx = Math.min(Math.floor(scaled), stops.length - 2);
    localT = scaled - idx;
    a = stops[idx]!;
    b = stops[idx + 1]!;
  }

  const r = Math.round((a.r + (b.r - a.r) * localT) * 255);
  const g = Math.round((a.g + (b.g - a.g) * localT) * 255);
  const bl = Math.round((a.b + (b.b - a.b) * localT) * 255);
  return [
    Math.max(0, Math.min(255, r)),
    Math.max(0, Math.min(255, g)),
    Math.max(0, Math.min(255, bl)),
  ];
}

/**
 * Projects a local cell `(dx, dy)` inside a `width × height` box onto a 0..1
 * axis tilted by `angleDeg` (0 = horizontal left→right, 90 = vertical top→bottom).
 */
export function sampleGradientAt(
  dx: number,
  dy: number,
  width: number,
  height: number,
  angleDeg: number,
): number {
  const rad = (angleDeg * Math.PI) / 180;
  const rawCos = Math.cos(rad);
  const rawSin = Math.sin(rad);
  const cos = Math.abs(rawCos) < 1e-12 ? 0 : rawCos;
  const sin = Math.abs(rawSin) < 1e-12 ? 0 : rawSin;

  const maxX = Math.max(0, width - 1);
  const maxY = Math.max(0, height - 1);

  // Project the four corners so the gradient spans [0, 1] cleanly at any angle.
  const c0 = 0;
  const c1 = maxX * cos;
  const c2 = maxY * sin;
  const c3 = maxX * cos + maxY * sin;
  const minProj = Math.min(c0, c1, c2, c3);
  const maxProj = Math.max(c0, c1, c2, c3);
  const span = maxProj - minProj;
  if (span <= 0) return 0;

  return (dx * cos + dy * sin - minProj) / span;
}

interface ClipRect {
  x1: number;
  y1: number;
  x2: number;
  y2: number;
}

function getVisibleClipRect(
  box: BoxRenderable,
  bufWidth: number,
  bufHeight: number,
): ClipRect | null {
  if (box.isDestroyed || !box.visible) return null;

  let x1 = Math.max(0, Math.floor(box.x));
  let y1 = Math.max(0, Math.floor(box.y));
  let x2 = Math.min(bufWidth, Math.floor(box.x + box.width));
  let y2 = Math.min(bufHeight, Math.floor(box.y + box.height));

  let parent = box.parent as Renderable | null;
  while (parent) {
    if (!parent.visible) return null;
    if (parent.overflow === 'hidden' || parent.overflow === 'scroll') {
      x1 = Math.max(x1, Math.floor(parent.x));
      y1 = Math.max(y1, Math.floor(parent.y));
      x2 = Math.min(x2, Math.floor(parent.x + parent.width));
      y2 = Math.min(y2, Math.floor(parent.y + parent.height));
    }
    parent = parent.parent as Renderable | null;
  }

  if (x1 >= x2 || y1 >= y2) return null;
  return { x1, y1, x2, y2 };
}

export interface GradientSignature {
  Element: OpenTUIComponentElement<BoxRenderable>;
  Args: {
    /** Built-in gradient preset name. Mutually exclusive with `colors`. Defaults to `"vice"`. */
    name?: GradientName;
    /** Custom list of color stops. Mutually exclusive with `name`. */
    colors?: readonly ColorInput[];
    /** Gradient direction in degrees (0 = horizontal, 45 = diagonal, 90 = vertical). Defaults to `0`. */
    angle?: number;
    /** Continuously shift the gradient phase over time. Defaults to `false`. */
    animated?: boolean;
    /** Cycles per second when `animated` is true. Defaults to `0.35`. */
    speed?: number;
    /** Animation tick rate in FPS when `animated` is true. Defaults to `30`. */
    fps?: number;
    /** Optional 0..1 phase offset (useful for manual/deterministic animation). */
    phase?: number;
    /** Style props forwarded to the wrapping `<Box>`. */
    style?: BoxProps['style'];
    /** Whether to draw a border on the wrapping `<Box>`. */
    border?: BoxProps['border'];
    /** Border style forwarded to the wrapping `<Box>`. */
    borderStyle?: BoxProps['borderStyle'];
    /** Border title forwarded to the wrapping `<Box>`. */
    title?: BoxProps['title'];
  };
  Blocks: {
    default: [];
  };
}

/**
 * Post-processing gradient container.
 *
 * Wraps any OpenTUI subtree (`<Text>`, `<Box>` borders, `<AsciiFont>`, `<Spinner>`, etc.)
 * and recolors its rendered foreground cells in a renderer post-process pass scoped
 * to this box's visible screen bounds.
 */
export default class Gradient extends Component<GradientSignature> {
  private renderer = useRenderer(this);
  private box: BoxRenderable | null = null;
  private animPhase = 0;
  private tickHandle: AnimationTickHandle;

  constructor(owner: Owner, args: GradientSignature['Args']) {
    super(owner, args);

    this.renderer.addPostProcessFn(this.applyGradient);

    this.tickHandle = onAnimationTick(this, this.activeFps, (deltaMs) => {
      const speed = this.args.speed ?? 0.35;
      this.animPhase = (this.animPhase + (deltaMs / 1000) * speed) % 1;
      this.box?.requestRender();
    });

    registerDestructor(this, () => {
      if (!this.renderer.isDestroyed) {
        this.renderer.removePostProcessFn(this.applyGradient);
      }
    });
  }

  private get activeFps(): number | undefined {
    return this.args.animated ? (this.args.fps ?? 30) : undefined;
  }

  private get stops(): RGBA[] {
    const { name, colors } = this.args;
    if (name && colors) {
      throw new Error(
        'The `name` and `colors` args on <Gradient> are mutually exclusive',
      );
    }

    const rawStops: readonly ColorInput[] =
      colors ?? GRADIENT_PRESETS[name ?? 'vice'];
    return rawStops.map((c) => parseColor(c));
  }

  /**
   * Re-invoked via `@ref` whenever any gradient visual arg changes so OpenTUI
   * repaints the post-processed region and updates animation cadence.
   */
  get syncBox(): (box: BoxRenderable) => void {
    void this.args.name;
    void this.args.colors;
    void this.args.angle;
    void this.args.phase;
    void this.args.speed;
    const fps = this.activeFps;

    return (box: BoxRenderable) => {
      this.box = box;
      this.tickHandle.setFps(fps);
      box.requestRender();
    };
  }

  private applyGradient = (buffer: OptimizedBuffer): void => {
    const box = this.box;
    if (!box) return;

    const clip = getVisibleClipRect(box, buffer.width, buffer.height);
    if (!clip) return;

    const stops = this.stops;
    if (stops.length === 0) return;

    const angle = this.args.angle ?? 0;
    const animated = Boolean(this.args.animated);
    const manualPhase = this.args.phase ?? 0;
    const totalPhase = manualPhase + (animated ? this.animPhase : 0);
    const cyclic = animated || manualPhase !== 0;

    const boxX = Math.floor(box.x);
    const boxY = Math.floor(box.y);
    const boxWidth = Math.max(1, Math.floor(box.width));
    const boxHeight = Math.max(1, Math.floor(box.height));

    buffer.withBuffers(({ width, char, fg }) => {
      for (let y = clip.y1; y < clip.y2; y++) {
        const dy = y - boxY;
        const rowOffset = y * width;
        for (let x = clip.x1; x < clip.x2; x++) {
          const idx = rowOffset + x;
          const code = char[idx];
          // Leave blank/space cells untouched so background fill and spacing stay clean.
          if (code === 0 || code === 32) continue;

          const baseT = sampleGradientAt(
            x - boxX,
            dy,
            boxWidth,
            boxHeight,
            angle,
          );
          const [r, g, b] = interpolateGradient(
            stops,
            baseT + totalPhase,
            cyclic,
          );
          const fgBase = idx * 4;
          fg[fgBase] = r;
          fg[fgBase + 1] = g;
          fg[fgBase + 2] = b;
          const alpha = fg[fgBase + 3]! & 255;
          fg[fgBase + 3] = alpha > 0 ? alpha : 255;
        }
      }
    });
  };

  <template>
    <Box
      @ref={{this.syncBox}}
      @style={{@style}}
      @border={{@border}}
      @borderStyle={{@borderStyle}}
      @title={{@title}}
      ...attributes
    >
      {{yield}}
    </Box>
  </template>
}
