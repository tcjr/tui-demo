import Component from '@glimmer/component';
import type Owner from '@ember/owner';
import {
  RGBA,
  parseColor,
  type BoxRenderable,
  type MouseEvent,
  type OptimizedBuffer,
} from '@opentui/core';
import {
  Box,
  on,
  onAnimationTick,
  onResize,
  type AnimationTickHandle,
  type BoxProps,
  type OpenTUIComponentElement,
} from 'opentui-ember';

export type FishSizeTier = 'tiny' | 'small' | 'medium' | 'large';
export type FishDirection = 1 | -1;

export interface FishPalette {
  readonly name: string;
  readonly body: string;
  readonly accent: string;
  readonly eye: string;
  readonly bodyRgba: RGBA;
  readonly accentRgba: RGBA;
  readonly eyeRgba: RGBA;
}

export interface FishSpecies {
  readonly id: string;
  readonly name: string;
  readonly size: FishSizeTier;
  readonly width: number;
  readonly height: number;
  readonly minTankWidth: number;
  readonly minSwimHeight: number;
  readonly rightFrames: readonly [readonly string[], readonly string[]];
  readonly leftFrames: readonly [readonly string[], readonly string[]];
  readonly rightMask: readonly string[];
  readonly leftMask: readonly string[];
  readonly speedRange: readonly [number, number];
  readonly tailSpeed: number;
  readonly layerBase: number;
}

export interface Fish {
  readonly id: number;
  species: FishSpecies;
  readonly palette: FishPalette;
  x: number;
  baseY: number;
  y: number;
  direction: FishDirection;
  speed: number;
  bobAmplitude: number;
  bobFrequency: number;
  phase: number;
  tailPhase: number;
  tailSpeed: number;
  layer: number;
}

export interface Bubble {
  x: number;
  y: number;
  speed: number;
  phase: number;
  char: string;
}

export interface SeaweedStrand {
  x: number;
  height: number;
  phase: number;
  swaySpeed: number;
  color: RGBA;
}

export interface SeabedFeature {
  x: number;
  char: string;
  color: RGBA;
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

export interface AquariumState {
  width: number;
  height: number;
  time: number;
  nextFishId: number;
  fish: Fish[];
  bubbles: Bubble[];
  seaweed: SeaweedStrand[];
  seabed: SeabedFeature[];
}

export const MAX_FISH = 60;
const MAX_BUBBLES = 48;

const MIRROR_CHAR_MAP: Record<string, string> = {
  '<': '>',
  '>': '<',
  '(': ')',
  ')': '(',
  '/': '\\',
  '\\': '/',
  '{': '}',
  '}': '{',
  '[': ']',
  ']': '[',
  '`': "'",
  "'": '`',
  '«': '»',
  '»': '«',
  '‹': '›',
  '›': '‹',
};

/** Horizontally mirrors an ASCII sprite line, swapping directional glyphs. */
export function mirrorSpriteLine(line: string): string {
  let out = '';
  for (let i = line.length - 1; i >= 0; i--) {
    const ch = line[i]!;
    out += MIRROR_CHAR_MAP[ch] ?? ch;
  }
  return out;
}

function mirrorMaskLine(line: string): string {
  let out = '';
  for (let i = line.length - 1; i >= 0; i--) {
    out += line[i]!;
  }
  return out;
}

function makePalette(
  name: string,
  body: string,
  accent: string,
  eye = '#ffffff',
): FishPalette {
  return {
    name,
    body,
    accent,
    eye,
    bodyRgba: parseColor(body),
    accentRgba: parseColor(accent),
    eyeRgba: parseColor(eye),
  };
}

export const FISH_PALETTES: readonly FishPalette[] = [
  makePalette('clownfish', '#fb923c', '#fff7ed', '#fef08a'),
  makePalette('regal-tang', '#38bdf8', '#facc15', '#ffffff'),
  makePalette('coral-koi', '#fb7185', '#fde047', '#ffffff'),
  makePalette('emerald-wrasse', '#34d399', '#a7f3d0', '#fef9c3'),
  makePalette('golden-butterfly', '#fbbf24', '#fef3c7', '#ffffff'),
  makePalette('electric-orchid', '#c084fc', '#f472b6', '#ffffff'),
  makePalette('crimson-betta', '#f87171', '#fdba74', '#fef9c3'),
  makePalette('neon-tetra', '#22d3ee', '#f43f5e', '#ffffff'),
  makePalette('sunburst-anthias', '#f472b6', '#fb923c', '#fef9c3'),
  makePalette('lime-damsel', '#a3e635', '#38bdf8', '#ffffff'),
];

interface SpeciesDefinition {
  id: string;
  name: string;
  size: FishSizeTier;
  minTankWidth: number;
  minSwimHeight: number;
  rightFrames: readonly [readonly string[], readonly string[]];
  rightMask: readonly string[];
  speedRange: readonly [number, number];
  tailSpeed: number;
  layerBase: number;
}

function createSpecies(def: SpeciesDefinition): FishSpecies {
  const height = def.rightFrames[0].length;
  const width = def.rightFrames[0][0]?.length ?? 0;
  const leftFrames: [readonly string[], readonly string[]] = [
    def.rightFrames[0].map(mirrorSpriteLine),
    def.rightFrames[1].map(mirrorSpriteLine),
  ];
  const leftMask = def.rightMask.map(mirrorMaskLine);

  return {
    ...def,
    width,
    height,
    leftFrames,
    leftMask,
  };
}

export const FISH_SPECIES: readonly FishSpecies[] = [
  createSpecies({
    id: 'minnow',
    name: 'Minnow',
    size: 'tiny',
    minTankWidth: 10,
    minSwimHeight: 1,
    rightFrames: [['><((°>'], ['}-((°>']],
    rightMask: ['aabaeb'],
    speedRange: [5.5, 9.0],
    tailSpeed: 5.5,
    layerBase: 0,
  }),
  createSpecies({
    id: 'neon',
    name: 'Neon Dart',
    size: 'tiny',
    minTankWidth: 10,
    minSwimHeight: 1,
    rightFrames: [['>=*°>'], ['}=*°>']],
    rightMask: ['abaeb'],
    speedRange: [6.0, 9.5],
    tailSpeed: 6.0,
    layerBase: 0,
  }),
  createSpecies({
    id: 'clownfish',
    name: 'Clownfish',
    size: 'small',
    minTankWidth: 26,
    minSwimHeight: 7,
    rightFrames: [
      ['   _.--. ', '>=(  ))°>', "   `-^-' "],
      ['   _.--. ', '}=(  ))°>', "   `-^-' "],
    ],
    rightMask: ['   abbbb ', 'aabbaaaeb', '   bbabb '],
    speedRange: [3.8, 6.2],
    tailSpeed: 4.2,
    layerBase: 10,
  }),
  createSpecies({
    id: 'puffer',
    name: 'Puffer',
    size: 'small',
    minTankWidth: 26,
    minSwimHeight: 7,
    rightFrames: [
      ['   .---. ', '>=( ~  °>', "   `---' "],
      ['   .---. ', '}=( ~  °>', "   `---' "],
    ],
    rightMask: ['   bbbbb ', 'aabbabbeb', '   bbbbb '],
    speedRange: [3.2, 5.2],
    tailSpeed: 3.8,
    layerBase: 10,
  }),
  createSpecies({
    id: 'tang',
    name: 'Regal Tang',
    size: 'medium',
    minTankWidth: 50,
    minSwimHeight: 13,
    rightFrames: [
      [
        '      _.-._    ',
        '  |\\ /  )))`.  ',
        '  | X   ))) °> ',
        "  |/ \\  ))).'  ",
        "      `-^-'    ",
      ],
      [
        '      _.-._    ',
        '  (\\ /  )))`.  ',
        '   )X   ))) °> ',
        "  (/ \\  ))).'  ",
        "      `-^-'    ",
      ],
    ],
    rightMask: [
      '      aaaaa    ',
      '  aa b  aaabb  ',
      '  aaa   aaa eb ',
      '  aa b  aaabb  ',
      '      bbabb    ',
    ],
    speedRange: [2.4, 4.2],
    tailSpeed: 3.2,
    layerBase: 20,
  }),
  createSpecies({
    id: 'koi',
    name: 'Reef Koi',
    size: 'large',
    minTankWidth: 74,
    minSwimHeight: 18,
    rightFrames: [
      [
        '          ___         ',
        "      _.-'   `-._     ",
        "|\\  .'   )))     `.   ",
        '| \\/    )))))   °  \\  ',
        '| /\\    )))))    __/  ',
        "|/  `._  )))   .'     ",
        "       `-.__.-'       ",
      ],
      [
        '          ___         ',
        "      _.-'   `-._     ",
        "(\\  .'   )))     `.   ",
        ' )\\/    )))))   °  \\  ',
        ' )/\\    )))))    __/  ',
        "(/  `._  )))   .'     ",
        "       `-.__.-'       ",
      ],
    ],
    rightMask: [
      '          aaa         ',
      '      bbbb   bbbb     ',
      'aa  bb   aaa     bb   ',
      'aaaa    aaaaa   e  b  ',
      'aaaa    aaaaa    bbb  ',
      'aa  bbb  aaa   bb     ',
      '       bbbbbbbb       ',
    ],
    speedRange: [1.4, 2.6],
    tailSpeed: 2.4,
    layerBase: 30,
  }),
];

const SIZE_TIER_ORDER: readonly FishSizeTier[] = [
  'tiny',
  'small',
  'medium',
  'large',
];

const SURFACE_CHARS = ['~', '≈', '∼', '~', ' ', '~', '∼', '≈'] as const;
const SURFACE_FG_LIGHT = parseColor('#7dd3fc');
const SURFACE_FG_MID = parseColor('#38bdf8');
const BUBBLE_FG = parseColor('#bae6fd');
const SAND_TOP_BG = parseColor('#2d2216');
const SAND_DEEP_BG = parseColor('#211910');
const SAND_FG_LIGHT = parseColor('#b59461');
const SAND_FG_MID = parseColor('#8c7352');
const SAND_FG_DARK = parseColor('#6e593e');

const SEAWEED_COLORS: readonly RGBA[] = [
  parseColor('#15803d'),
  parseColor('#16a34a'),
  parseColor('#22c55e'),
  parseColor('#10b981'),
];

const SEABED_CORAL_COLORS: readonly RGBA[] = [
  parseColor('#f472b6'),
  parseColor('#fb7185'),
  parseColor('#2dd4bf'),
  parseColor('#c084fc'),
  parseColor('#f59e0b'),
  parseColor('#94a3b8'),
];

function clamp(value: number, min: number, max: number): number {
  return Math.max(min, Math.min(max, value));
}

function randomRange(rng: () => number, min: number, max: number): number {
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

/** Returns all fish species that fit comfortably in the given tank dimensions. */
export function getAvailableSpecies(
  width: number,
  height: number,
): FishSpecies[] {
  const layout = getTankLayout(width, height);
  const fitting = FISH_SPECIES.filter(
    (species) =>
      layout.width >= species.minTankWidth &&
      layout.swimHeight >= species.minSwimHeight &&
      species.width <= Math.max(1, layout.width - 2) &&
      species.height <= layout.swimHeight,
  );
  return fitting.length > 0 ? fitting : [FISH_SPECIES[0]!];
}

/** Returns the distinct fish size tiers unlocked for the given tank dimensions. */
export function getAvailableSizeTiers(
  width: number,
  height: number,
): FishSizeTier[] {
  const available = new Set(
    getAvailableSpecies(width, height).map((s) => s.size),
  );
  return SIZE_TIER_ORDER.filter((tier) => available.has(tier));
}

/** Scales the default starting fish population to screen real estate. */
export function defaultFishCountForTank(width: number, height: number): number {
  const area = Math.max(1, Math.floor(width)) * Math.max(1, Math.floor(height));
  return clamp(Math.round(area / 320), 4, 14);
}

/** Picks a fish species weighted toward larger tiers as screen area grows. */
export function pickWeightedSpecies(
  width: number,
  height: number,
  rng: () => number = Math.random,
): FishSpecies {
  const available = getAvailableSpecies(width, height);
  if (available.length === 1) return available[0]!;

  const area = width * height;
  const largeBias = clamp((area - 1400) / 3000, 0, 1);

  const weights = available.map((species) => {
    switch (species.size) {
      case 'tiny':
        return 1.3 - largeBias * 0.35;
      case 'small':
        return 1.5;
      case 'medium':
        return 1.0 + largeBias * 0.6;
      case 'large':
        return 0.55 + largeBias * 0.85;
    }
  });

  const totalWeight = weights.reduce((sum, w) => sum + w, 0);
  let target = rng() * totalWeight;
  for (let i = 0; i < available.length; i++) {
    target -= weights[i]!;
    if (target <= 0) return available[i]!;
  }
  return available[available.length - 1]!;
}

export interface CreateFishOptions {
  rng?: () => number;
  x?: number;
  y?: number;
  species?: FishSpecies;
  palette?: FishPalette;
  direction?: FishDirection;
  avoidPaletteName?: string;
}

/** Spawns a fish sized and bounded to the tank dimensions. */
export function createFish(
  id: number,
  width: number,
  height: number,
  options: CreateFishOptions = {},
): Fish {
  const rng = options.rng ?? Math.random;
  const layout = getTankLayout(width, height);
  const species = options.species ?? pickWeightedSpecies(width, height, rng);

  let palette = options.palette;
  if (!palette) {
    const candidates = options.avoidPaletteName
      ? FISH_PALETTES.filter((p) => p.name !== options.avoidPaletteName)
      : FISH_PALETTES;
    const pool = candidates.length > 0 ? candidates : FISH_PALETTES;
    palette = pool[Math.floor(rng() * pool.length)]!;
  }

  const minX = 1;
  const maxX = Math.max(minX, layout.width - species.width - 1);
  const x =
    options.x !== undefined
      ? clamp(options.x, minX, maxX)
      : randomRange(rng, minX, maxX);

  const minY = layout.swimTop;
  const maxY = Math.max(minY, layout.swimBottom - species.height);
  const baseY =
    options.y !== undefined
      ? clamp(options.y, minY, maxY)
      : randomRange(rng, minY, maxY);

  const direction: FishDirection = options.direction ?? (rng() < 0.5 ? 1 : -1);
  const speed = randomRange(rng, species.speedRange[0], species.speedRange[1]);
  const availableBobRoom = Math.max(0, (maxY - minY) / 2);
  const bobAmplitude = Math.min(availableBobRoom, randomRange(rng, 0.35, 1.05));
  const bobFrequency = randomRange(rng, 0.7, 1.45);
  const phase = rng() * Math.PI * 2;
  const tailPhase = rng() * 2;
  const tailSpeed = species.tailSpeed * randomRange(rng, 0.85, 1.15);
  const layer = species.layerBase + rng() * 5;

  return {
    id,
    species,
    palette,
    x,
    baseY,
    y: baseY,
    direction,
    speed,
    bobAmplitude,
    bobFrequency,
    phase,
    tailPhase,
    tailSpeed,
    layer,
  };
}

function generateScenery(
  width: number,
  height: number,
  rng: () => number,
): { seaweed: SeaweedStrand[]; seabed: SeabedFeature[] } {
  const layout = getTankLayout(width, height);
  const seaweed: SeaweedStrand[] = [];
  const seabed: SeabedFeature[] = [];

  if (layout.sandHeight === 0 || layout.width < 12) {
    return { seaweed, seabed };
  }

  // Seaweed clusters scaled to tank width and swim height.
  if (layout.swimHeight >= 5) {
    const clusterCount = clamp(Math.floor(layout.width / 14), 1, 12);
    const maxKelpHeight = clamp(Math.floor(layout.swimHeight * 0.45), 2, 11);
    const minKelpHeight = Math.min(2, maxKelpHeight);

    for (let i = 0; i < clusterCount; i++) {
      const slotCenter = ((i + 0.5) / clusterCount) * (layout.width - 4) + 2;
      const baseX = clamp(
        Math.round(slotCenter + randomRange(rng, -3, 3)),
        1,
        layout.width - 2,
      );
      const strandsInCluster = rng() < 0.6 && layout.width >= 30 ? 2 : 1;

      for (let s = 0; s < strandsInCluster; s++) {
        const x = clamp(baseX + s * 2, 1, layout.width - 2);
        const strandHeight = Math.round(
          randomRange(rng, minKelpHeight, maxKelpHeight),
        );
        seaweed.push({
          x,
          height: strandHeight,
          phase: rng() * Math.PI * 2,
          swaySpeed: randomRange(rng, 1.1, 2.0),
          color: SEAWEED_COLORS[Math.floor(rng() * SEAWEED_COLORS.length)]!,
        });
      }
    }
  }

  // Seabed pebbles and small coral tufts along the ocean floor.
  const featureCount = clamp(Math.floor(layout.width / 7), 2, 24);
  const featureChars = ['o', '·', 'Y', 'v', '*', '^'] as const;
  for (let i = 0; i < featureCount; i++) {
    const x = clamp(
      Math.floor(randomRange(rng, 1, layout.width - 1)),
      1,
      layout.width - 2,
    );
    const char = featureChars[Math.floor(rng() * featureChars.length)]!;
    const color =
      SEABED_CORAL_COLORS[Math.floor(rng() * SEABED_CORAL_COLORS.length)]!;
    seabed.push({ x, char, color });
  }

  return { seaweed, seabed };
}

function createBubble(
  width: number,
  height: number,
  rng: () => number,
  originX?: number,
  originY?: number,
): Bubble {
  const layout = getTankLayout(width, height);
  const x =
    originX !== undefined
      ? clamp(originX, 1, Math.max(1, layout.width - 2))
      : randomRange(rng, 1, Math.max(1, layout.width - 2));
  const y =
    originY !== undefined
      ? clamp(
          originY,
          layout.swimTop,
          Math.max(layout.swimTop, layout.swimBottom - 1),
        )
      : Math.max(layout.swimTop, layout.swimBottom - 1);
  const chars = ['·', '°', 'o', '○'] as const;
  return {
    x,
    y,
    speed: randomRange(rng, 2.2, 4.6),
    phase: rng() * Math.PI * 2,
    char: chars[Math.floor(rng() * chars.length)]!,
  };
}

export interface CreateAquariumOptions {
  fishCount?: number;
  rng?: () => number;
}

/** Creates a populated virtual aquarium state scaled to the given tank dimensions. */
export function createAquariumState(
  width: number,
  height: number,
  options: CreateAquariumOptions = {},
): AquariumState {
  const rng = options.rng ?? Math.random;
  const safeW = Math.max(1, Math.floor(width));
  const safeH = Math.max(1, Math.floor(height));
  const layout = getTankLayout(safeW, safeH);
  const targetCount = clamp(
    options.fishCount ?? defaultFishCountForTank(safeW, safeH),
    0,
    MAX_FISH,
  );
  const available = getAvailableSpecies(safeW, safeH);
  const { seaweed, seabed } = generateScenery(safeW, safeH, rng);

  const fish: Fish[] = [];
  let nextFishId = 1;
  let lastPaletteName: string | undefined;

  // Ensure visual variety on initial spawn by spreading across available size tiers
  // and stratified vertical swim lanes.
  const tiers = getAvailableSizeTiers(safeW, safeH);

  for (let i = 0; i < targetCount; i++) {
    let species: FishSpecies;
    if (i < tiers.length) {
      const tier = tiers[i]!;
      const tierSpecies = available.filter((s) => s.size === tier);
      species = tierSpecies[Math.floor(rng() * tierSpecies.length)]!;
    } else {
      species = pickWeightedSpecies(safeW, safeH, rng);
    }

    const minY = layout.swimTop;
    const maxY = Math.max(minY, layout.swimBottom - species.height);
    const laneT = targetCount > 1 ? i / (targetCount - 1) : 0.5;
    const laneJitter = randomRange(rng, -0.1, 0.1);
    const y = clamp(
      minY + (maxY - minY) * clamp(laneT + laneJitter, 0, 1),
      minY,
      maxY,
    );

    const spawned = createFish(nextFishId++, safeW, safeH, {
      rng,
      species,
      y,
      avoidPaletteName: lastPaletteName,
    });
    lastPaletteName = spawned.palette.name;
    fish.push(spawned);
  }

  const initialBubbles = clamp(Math.floor(safeW / 20), 2, 8);
  const bubbles: Bubble[] = [];
  for (let i = 0; i < initialBubbles; i++) {
    bubbles.push(
      createBubble(
        safeW,
        safeH,
        rng,
        undefined,
        randomRange(
          rng,
          layout.swimTop,
          Math.max(layout.swimTop, layout.swimBottom - 1),
        ),
      ),
    );
  }

  return {
    width: safeW,
    height: safeH,
    time: 0,
    nextFishId,
    fish,
    bubbles,
    seaweed,
    seabed,
  };
}

/** Adds one fish (up to MAX_FISH) scaled to the current tank size. */
export function addFishToState(
  state: AquariumState,
  options: CreateFishOptions = {},
): Fish | null {
  if (state.fish.length >= MAX_FISH) return null;

  const rng = options.rng ?? Math.random;
  const lastPaletteName = state.fish[state.fish.length - 1]?.palette.name;
  const fish = createFish(state.nextFishId++, state.width, state.height, {
    avoidPaletteName: lastPaletteName,
    ...options,
    rng,
  });
  state.fish.push(fish);

  // Release a couple of tiny welcome bubbles where the new fish appears.
  spawnBubbleBurst(
    state,
    2,
    fish.x + Math.floor(fish.species.width / 2),
    rng,
    fish.y,
  );

  return fish;
}

/** Removes the most recently added fish from the tank. */
export function removeFishFromState(state: AquariumState): Fish | undefined {
  return state.fish.pop();
}

/** Releases a cluster of rising bubbles into the tank. */
export function spawnBubbleBurst(
  state: AquariumState,
  count = 6,
  originX?: number,
  rng: () => number = Math.random,
  originY?: number,
): void {
  const layout = getTankLayout(state.width, state.height);
  if (layout.swimHeight <= 1) return;

  for (let i = 0; i < count; i++) {
    if (state.bubbles.length >= MAX_BUBBLES) {
      state.bubbles.shift();
    }
    const jitterX =
      originX !== undefined ? originX + randomRange(rng, -2.5, 2.5) : undefined;
    const jitterY =
      originY !== undefined
        ? originY + randomRange(rng, -0.5, 1.5)
        : layout.swimBottom - 1 - rng() * 1.5;
    state.bubbles.push(
      createBubble(state.width, state.height, rng, jitterX, jitterY),
    );
  }
}

/** Adapts fish bounds, sizes, bubbles, and scenery when the tank is resized. */
export function resizeAquariumState(
  state: AquariumState,
  width: number,
  height: number,
  rng: () => number = Math.random,
): void {
  const safeW = Math.max(1, Math.floor(width));
  const safeH = Math.max(1, Math.floor(height));
  if (state.width === safeW && state.height === safeH) return;

  const prevW = Math.max(1, state.width);
  const prevH = Math.max(1, state.height);
  state.width = safeW;
  state.height = safeH;

  const layout = getTankLayout(safeW, safeH);
  const available = getAvailableSpecies(safeW, safeH);

  for (const fish of state.fish) {
    // If the terminal shrank too small for this fish's current species, downscale it cleanly.
    const stillFits =
      fish.species.width <= Math.max(1, layout.width - 2) &&
      fish.species.height <= layout.swimHeight;
    if (!stillFits) {
      fish.species = available[available.length - 1]!;
      fish.speed = clamp(
        fish.speed,
        fish.species.speedRange[0],
        fish.species.speedRange[1],
      );
    }

    const minX = 1;
    const maxX = Math.max(minX, layout.width - fish.species.width - 1);
    const minY = layout.swimTop;
    const maxY = Math.max(minY, layout.swimBottom - fish.species.height);

    fish.x = clamp((fish.x / prevW) * safeW, minX, maxX);
    fish.baseY = clamp((fish.baseY / prevH) * safeH, minY, maxY);
    fish.y = clamp(fish.baseY, minY, maxY);
    fish.bobAmplitude = Math.min(
      fish.bobAmplitude,
      Math.max(0, (maxY - minY) / 2),
    );
  }

  for (const bubble of state.bubbles) {
    bubble.x = clamp((bubble.x / prevW) * safeW, 1, Math.max(1, safeW - 2));
    bubble.y = clamp(
      bubble.y,
      layout.swimTop,
      Math.max(layout.swimTop, layout.swimBottom - 1),
    );
  }

  const scenery = generateScenery(safeW, safeH, rng);
  state.seaweed = scenery.seaweed;
  state.seabed = scenery.seabed;
}

/** Advances fish motion, tail wags, vertical bobbing, and rising bubbles by `deltaSeconds`. */
export function stepAquariumState(
  state: AquariumState,
  deltaSeconds: number,
  rng: () => number = Math.random,
): void {
  const dt = clamp(deltaSeconds, 0, 0.25);
  if (dt <= 0) return;

  state.time += dt;
  const layout = getTankLayout(state.width, state.height);

  for (const fish of state.fish) {
    const minX = 1;
    const maxX = Math.max(minX, layout.width - fish.species.width - 1);

    if (maxX > minX) {
      fish.x += fish.direction * fish.speed * dt;
      if (fish.x >= maxX) {
        fish.x = maxX;
        fish.direction = -1;
      } else if (fish.x <= minX) {
        fish.x = minX;
        fish.direction = 1;
      }
    } else {
      fish.x = minX;
    }

    const minY = layout.swimTop;
    const maxY = Math.max(minY, layout.swimBottom - fish.species.height);
    const bobOffset =
      Math.sin(state.time * fish.bobFrequency + fish.phase) * fish.bobAmplitude;
    fish.y = clamp(fish.baseY + bobOffset, minY, maxY);
    fish.tailPhase = (fish.tailPhase + dt * fish.tailSpeed) % 2;

    // Occasional tiny bubble from a swimming fish's mouth.
    if (state.bubbles.length < MAX_BUBBLES && rng() < dt * 0.16) {
      const mouthX =
        fish.direction === 1 ? fish.x + fish.species.width : fish.x - 1;
      const mouthY = fish.y + Math.floor(fish.species.height / 2);
      state.bubbles.push(
        createBubble(state.width, state.height, rng, mouthX, mouthY),
      );
    }
  }

  // Advance rising bubbles and pop any that reach the water surface.
  for (let i = state.bubbles.length - 1; i >= 0; i--) {
    const bubble = state.bubbles[i]!;
    bubble.y -= bubble.speed * dt;
    if (bubble.y < layout.swimTop) {
      state.bubbles.splice(i, 1);
    }
  }

  // Keep a calm ambient stream of seabed bubbles.
  const desiredAmbient = clamp(Math.floor(state.width / 24), 1, 6);
  if (
    layout.swimHeight > 2 &&
    state.bubbles.length < desiredAmbient &&
    rng() < dt * 1.6
  ) {
    state.bubbles.push(createBubble(state.width, state.height, rng));
  }
}

function buildWaterRowColors(height: number): RGBA[] {
  const colors: RGBA[] = [];
  const denom = Math.max(1, height - 1);

  for (let row = 0; row < height; row++) {
    const t = row / denom;
    // Sunlit cyan-blue surface transitioning into tranquil deep ocean navy.
    const r = Math.round(12 + (5 - 12) * t);
    const g = Math.round(74 + (20 - 74) * t);
    const b = Math.round(112 + (42 - 112) * t);
    colors.push(RGBA.fromInts(r, g, b, 255));
  }
  return colors;
}

/** Paints the full aquarium scene (water, waves, seaweed, seabed, bubbles, fish) into `buffer`. */
export function renderAquariumToBuffer(
  buffer: OptimizedBuffer,
  state: AquariumState,
  originX: number,
  originY: number,
): void {
  const { width, height } = state;
  if (width <= 0 || height <= 0) return;

  const layout = getTankLayout(width, height);
  const waterRows = buildWaterRowColors(height);

  const plot = (
    col: number,
    row: number,
    char: string,
    fg: RGBA,
    bg: RGBA,
  ): void => {
    if (col < 0 || col >= width || row < 0 || row >= height) return;
    const screenX = originX + col;
    const screenY = originY + row;
    if (
      screenX < 0 ||
      screenX >= buffer.width ||
      screenY < 0 ||
      screenY >= buffer.height
    ) {
      return;
    }
    buffer.setCell(screenX, screenY, char, fg, bg);
  };

  // 1. Water gradient backdrop
  for (let row = 0; row < height; row++) {
    const bg =
      row >= layout.swimBottom
        ? row === layout.swimBottom
          ? SAND_TOP_BG
          : SAND_DEEP_BG
        : waterRows[row]!;
    buffer.fillRect(originX, originY + row, width, 1, bg);
  }

  // 2. Gentle animated water surface waves
  if (layout.surfaceRow >= 0) {
    const surfaceBg = waterRows[layout.surfaceRow]!;
    const shift = Math.floor(state.time * 2.5);
    for (let col = 0; col < width; col++) {
      const idx = (col + shift) % SURFACE_CHARS.length;
      const ch = SURFACE_CHARS[idx]!;
      if (ch === ' ') continue;
      const fg = (col + shift) % 3 === 0 ? SURFACE_FG_LIGHT : SURFACE_FG_MID;
      plot(col, layout.surfaceRow, ch, fg, surfaceBg);
    }
  }

  // 3. Sandy seabed & coral/pebble accents
  if (layout.sandHeight > 0) {
    for (let sRow = 0; sRow < layout.sandHeight; sRow++) {
      const row = layout.swimBottom + sRow;
      const bg = sRow === 0 ? SAND_TOP_BG : SAND_DEEP_BG;
      for (let col = 0; col < width; col++) {
        const pattern = (col * 7 + sRow * 13) % 11;
        let ch = '░';
        let fg = SAND_FG_MID;
        if (sRow === 0) {
          ch = pattern < 4 ? '░' : pattern < 8 ? '▒' : '·';
          fg = pattern < 5 ? SAND_FG_LIGHT : SAND_FG_MID;
        } else {
          ch = pattern < 5 ? '▒' : '░';
          fg = pattern < 6 ? SAND_FG_DARK : SAND_FG_MID;
        }
        plot(col, row, ch, fg, bg);
      }
    }

    for (const feature of state.seabed) {
      const row = layout.swimBottom;
      plot(feature.x, row, feature.char, feature.color, SAND_TOP_BG);
    }
  }

  // 4. Swaying seaweed rising from the seabed
  for (const strand of state.seaweed) {
    for (let k = 0; k < strand.height; k++) {
      const row = layout.swimBottom - 1 - k;
      if (row < layout.swimTop) break;
      const sway = Math.round(
        Math.sin(state.time * strand.swaySpeed + strand.phase + k * 0.55) *
          0.65,
      );
      const col = strand.x + sway;
      const ch =
        (k + Math.floor(state.time * 1.4 + strand.phase)) % 2 === 0 ? '(' : ')';
      plot(col, row, ch, strand.color, waterRows[row]!);
    }
  }

  // 5. Rising bubbles
  for (const bubble of state.bubbles) {
    const row = Math.round(bubble.y);
    if (row < layout.swimTop || row >= layout.swimBottom) continue;
    const wobble = Math.round(Math.sin(state.time * 2.4 + bubble.phase) * 0.5);
    const col = Math.round(bubble.x) + wobble;
    plot(col, row, bubble.char, BUBBLE_FG, waterRows[row]!);
  }

  // 6. Swimming fish painted back-to-front by layer
  const sortedFish = [...state.fish].sort((a, b) => a.layer - b.layer);
  for (const fish of sortedFish) {
    const frameIdx = Math.floor(fish.tailPhase) % 2;
    const frames =
      fish.direction === 1 ? fish.species.rightFrames : fish.species.leftFrames;
    const sprite = frames[frameIdx]!;
    const mask =
      fish.direction === 1 ? fish.species.rightMask : fish.species.leftMask;

    const baseCol = Math.round(fish.x);
    const baseRow = Math.round(fish.y);

    for (let dy = 0; dy < sprite.length; dy++) {
      const row = baseRow + dy;
      if (row < layout.swimTop || row >= layout.swimBottom) continue;
      const line = sprite[dy]!;
      const maskLine = mask[dy] ?? '';
      const bg = waterRows[row]!;

      for (let dx = 0; dx < line.length; dx++) {
        const ch = line[dx]!;
        if (ch === ' ') continue;
        const role = maskLine[dx] ?? 'b';
        const fg =
          role === 'e'
            ? fish.palette.eyeRgba
            : role === 'a'
              ? fish.palette.accentRgba
              : fish.palette.bodyRgba;
        plot(baseCol + dx, row, ch, fg, bg);
      }
    }
  }
}

export interface AquariumSignature {
  Element: OpenTUIComponentElement<BoxRenderable>;
  Args: {
    /** Mutable aquarium simulation state to step and paint. */
    state: AquariumState;
    /** Pause simulation ticks while keeping the tank rendered. */
    paused?: boolean;
    /** Animation frame rate in FPS. Defaults to `20`. */
    fps?: number;
    /** Bumped by callers to trigger an immediate repaint even while paused. */
    revision?: number;
    /** Called when the tank box dimensions change. */
    onResize?: (width: number, height: number) => void;
    /** Called when the user clicks inside the tank (tank-relative col, row). */
    onTankClick?: (x: number, y: number) => void;
    /** Style props forwarded to the tank `<Box>`. */
    style?: BoxProps['style'];
  };
}

/**
 * Animated virtual aquarium canvas backed by OpenTUI's `OptimizedBuffer`.
 */
export default class Aquarium extends Component<AquariumSignature> {
  private box: BoxRenderable | null = null;
  private tickHandle: AnimationTickHandle;

  constructor(owner: Owner, args: AquariumSignature['Args']) {
    super(owner, args);

    this.tickHandle = onAnimationTick(this, this.activeFps, (deltaMs) => {
      if (this.args.paused) return;
      stepAquariumState(this.args.state, deltaMs / 1000);
      this.box?.requestRender();
    });

    onResize(this, () => {
      this.box?.requestRender();
    });
  }

  private get activeFps(): number | undefined {
    return this.args.paused ? undefined : (this.args.fps ?? 20);
  }

  get syncBox(): (box: BoxRenderable) => void {
    void this.args.revision;
    void this.args.state;
    const fps = this.activeFps;

    return (box: BoxRenderable) => {
      this.box = box;
      this.tickHandle.setFps(fps);
      box.requestRender();
    };
  }

  handleMouseDown = (event: MouseEvent) => {
    const box = this.box;
    if (!box || !this.args.onTankClick) return;
    const localX = Math.floor(event.x - box.x);
    const localY = Math.floor(event.y - box.y);
    this.args.onTankClick(localX, localY);
  };

  drawTank = (buffer: OptimizedBuffer): void => {
    const box = this.box;
    if (!box || box.isDestroyed || !box.visible) return;

    const originX = Math.floor(box.x);
    const originY = Math.floor(box.y);
    const width = Math.floor(box.width);
    const height = Math.floor(box.height);
    if (width <= 0 || height <= 0) return;

    if (this.args.state.width !== width || this.args.state.height !== height) {
      resizeAquariumState(this.args.state, width, height);
      this.args.onResize?.(width, height);
    }

    renderAquariumToBuffer(buffer, this.args.state, originX, originY);
  };

  <template>
    <Box
      @ref={{this.syncBox}}
      @renderAfter={{this.drawTank}}
      @style={{@style}}
      {{on "mousedown" this.handleMouseDown}}
      ...attributes
    />
  </template>
}
