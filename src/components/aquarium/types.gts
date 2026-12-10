import type { ComponentLike } from '@glint/template';

export type FishSizeTier = 'tiny' | 'small' | 'medium' | 'large';
export type FishDirection = 1 | -1;

export interface FishPalette {
  readonly name: string;
  readonly body: string;
  readonly accent: string;
  readonly eye: string;
}

export interface FishSignature {
  Args: {
    palette: FishPalette;
    tankWidth: number;
    tankHeight: number;
    paused?: boolean;
    fps?: number;
    initialX?: number;
    initialY?: number;
    initialDirection?: FishDirection;
    speed?: number;
    layerOffset?: number;
    onBubble?: (x: number, y: number) => void;
  };
}

export interface FishSpeciesMeta {
  readonly speciesId: string;
  readonly speciesName: string;
  readonly sizeTier: FishSizeTier;
  readonly fishWidth: number;
  readonly fishHeight: number;
  readonly minTankWidth: number;
  readonly minSwimHeight: number;
  readonly speedRange: readonly [number, number];
  readonly tailSpeed: number;
  readonly layerBase: number;
}

export type FishSpeciesClass = ComponentLike<FishSignature> & FishSpeciesMeta;

export interface FishEntry {
  readonly id: number;
  readonly Species: FishSpeciesClass;
  readonly palette: FishPalette;
  readonly initialX: number;
  readonly initialY: number;
  readonly initialDirection: FishDirection;
  readonly layerOffset: number;
}

export interface BubbleEntry {
  readonly id: number;
  readonly x: number;
  readonly startY: number;
  readonly speed: number;
  readonly phase: number;
  readonly char: string;
}

export interface SeaweedEntry {
  readonly id: number;
  readonly x: number;
  readonly height: number;
  readonly phase: number;
  readonly swaySpeed: number;
  readonly color: string;
}

export interface SeabedFeature {
  readonly x: number;
  readonly char: string;
  readonly color: string;
}

export interface TankLayout {
  readonly width: number;
  readonly height: number;
  readonly surfaceRow: number;
  readonly sandHeight: number;
  readonly swimTop: number;
  readonly swimBottom: number;
  readonly swimHeight: number;
}

export const MAX_FISH = 32;
export const MAX_BUBBLES = 24;

export const FISH_PALETTES: readonly FishPalette[] = [
  { name: 'clownfish', body: '#fb923c', accent: '#fff7ed', eye: '#fef08a' },
  { name: 'regal-tang', body: '#38bdf8', accent: '#facc15', eye: '#ffffff' },
  { name: 'coral-koi', body: '#fb7185', accent: '#fde047', eye: '#ffffff' },
  {
    name: 'emerald-wrasse',
    body: '#34d399',
    accent: '#a7f3d0',
    eye: '#fef9c3',
  },
  {
    name: 'golden-butterfly',
    body: '#fbbf24',
    accent: '#fef3c7',
    eye: '#ffffff',
  },
  {
    name: 'electric-orchid',
    body: '#c084fc',
    accent: '#f472b6',
    eye: '#ffffff',
  },
  { name: 'crimson-betta', body: '#f87171', accent: '#fdba74', eye: '#fef9c3' },
  { name: 'neon-tetra', body: '#22d3ee', accent: '#f43f5e', eye: '#ffffff' },
  {
    name: 'sunburst-anthias',
    body: '#f472b6',
    accent: '#fb923c',
    eye: '#fef9c3',
  },
  { name: 'lime-damsel', body: '#a3e635', accent: '#38bdf8', eye: '#ffffff' },
];

export const SIZE_TIER_ORDER: readonly FishSizeTier[] = [
  'tiny',
  'small',
  'medium',
  'large',
];

export function clamp(value: number, min: number, max: number): number {
  return Math.max(min, Math.min(max, value));
}

export function randomRange(
  rng: () => number,
  min: number,
  max: number,
): number {
  return min + rng() * (max - min);
}

/** Computes vertical tank bands (surface, swim zone, sandy seabed) for a tank size. */
export function getTankLayout(width: number, height: number): TankLayout {
  const safeW = Math.max(1, Math.floor(width));
  const safeH = Math.max(1, Math.floor(height));
  const surfaceRow = safeH >= 4 ? 0 : -1;
  const sandHeight = safeH >= 12 ? 2 : safeH >= 6 ? 1 : 0;
  const swimTop = surfaceRow >= 0 ? 1 : 0;
  const swimBottom = Math.max(swimTop + 1, safeH - sandHeight);
  const swimHeight = Math.max(1, swimBottom - swimTop);

  return {
    width: safeW,
    height: safeH,
    surfaceRow,
    sandHeight,
    swimTop,
    swimBottom,
    swimHeight,
  };
}

/**
 * Scales the default starting fish population to screen real estate.  Floor is 4 which aligns
 * with `createSchoolForTank`, which seeds indices `0..tiers.length - 1` with one guaranteed
 * fish per unlocked size tier (up to 4 tiers: tiny, small, medium, large).
 * Ceiling is arbitrarily 10.
 */
export function defaultFishCountForTank(width: number, height: number): number {
  const area = Math.max(1, Math.floor(width)) * Math.max(1, Math.floor(height));
  return clamp(Math.round(area / 320), 4, 10);
}
