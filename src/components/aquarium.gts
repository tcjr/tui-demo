import Component from '@glimmer/component';
import type { BoxRenderable, MouseEvent } from '@opentui/core';
import {
  Box,
  on,
  type BoxProps,
  type OpenTUIComponentElement,
} from 'opentui-ember';
import Bubble from './aquarium/bubble.gts';
import Seabed from './aquarium/seabed.gts';
import Seaweed from './aquarium/seaweed.gts';
import {
  FISH_SPECIES,
  getAvailableSizeTiers,
  getAvailableSpecies,
  pickWeightedSpecies,
  speciesFitsTank,
} from './aquarium/species/index.gts';
import {
  FISH_PALETTES,
  MAX_BUBBLES,
  MAX_FISH,
  clamp,
  defaultFishCountForTank,
  getTankLayout,
  randomRange,
  type BubbleEntry,
  type FishDirection,
  type FishEntry,
  type FishPalette,
  type FishSizeTier,
  type FishSpeciesClass,
  type SeabedFeature,
  type SeaweedEntry,
  type TankLayout,
} from './aquarium/types.gts';
import WaterBackdrop from './aquarium/water-backdrop.gts';
import WaterSurface from './aquarium/water-surface.gts';

export {
  FISH_PALETTES,
  FISH_SPECIES,
  MAX_BUBBLES,
  MAX_FISH,
  defaultFishCountForTank,
  getAvailableSizeTiers,
  getAvailableSpecies,
  getTankLayout,
  pickWeightedSpecies,
  speciesFitsTank,
};
export {
  Clownfish,
  Minnow,
  NeonDart,
  Puffer,
  ReefKoi,
  RegalTang,
} from './aquarium/species/index.gts';
export type {
  BubbleEntry,
  FishDirection,
  FishEntry,
  FishPalette,
  FishSizeTier,
  FishSpeciesClass,
  SeabedFeature,
  SeaweedEntry,
  TankLayout,
};

const SEAWEED_COLORS = ['#15803d', '#16a34a', '#22c55e', '#10b981'] as const;
const SEABED_CORAL_COLORS = [
  '#f472b6',
  '#fb7185',
  '#2dd4bf',
  '#c084fc',
  '#f59e0b',
  '#94a3b8',
] as const;
const BUBBLE_CHARS = ['·', '°', 'o', '○'] as const;

export interface CreateFishEntryOptions {
  rng?: () => number;
  x?: number;
  y?: number;
  Species?: FishSpeciesClass;
  palette?: FishPalette;
  direction?: FishDirection;
  avoidPaletteName?: string;
}

/** Creates a fish descriptor (choosing a species component class scaled to tank size). */
export function createFishEntry(
  id: number,
  width: number,
  height: number,
  options: CreateFishEntryOptions = {},
): FishEntry {
  const rng = options.rng ?? Math.random;
  const layout = getTankLayout(width, height);
  const Species = options.Species ?? pickWeightedSpecies(width, height, rng);

  let palette = options.palette;
  if (!palette) {
    const candidates = options.avoidPaletteName
      ? FISH_PALETTES.filter((p) => p.name !== options.avoidPaletteName)
      : FISH_PALETTES;
    const pool = candidates.length > 0 ? candidates : FISH_PALETTES;
    palette = pool[Math.floor(rng() * pool.length)]!;
  }

  const minX = 1;
  const maxX = Math.max(minX, layout.width - Species.fishWidth - 1);
  const initialX =
    options.x !== undefined
      ? clamp(options.x, minX, maxX)
      : randomRange(rng, minX, maxX);

  const minY = layout.swimTop;
  const maxY = Math.max(minY, layout.swimBottom - Species.fishHeight);
  const initialY =
    options.y !== undefined
      ? clamp(options.y, minY, maxY)
      : randomRange(rng, minY, maxY);

  const initialDirection: FishDirection =
    options.direction ?? (rng() < 0.5 ? 1 : -1);

  return {
    id,
    Species,
    palette,
    initialX,
    initialY,
    initialDirection,
    layerOffset: rng() * 5,
  };
}

export interface CreateSchoolOptions {
  fishCount?: number;
  startId?: number;
  rng?: () => number;
}

/** Builds an initial diverse school of fish spread across available size tiers and lanes. */
export function createSchoolForTank(
  width: number,
  height: number,
  options: CreateSchoolOptions = {},
): FishEntry[] {
  const rng = options.rng ?? Math.random;
  const layout = getTankLayout(width, height);
  const targetCount = clamp(
    options.fishCount ?? defaultFishCountForTank(layout.width, layout.height),
    0,
    MAX_FISH,
  );
  console.log(
    `Based on tank size (${width}x${height}), adding ${targetCount} fish to tank`,
  );
  const available = getAvailableSpecies(layout.width, layout.height);
  const tiers = getAvailableSizeTiers(layout.width, layout.height);

  const school: FishEntry[] = [];
  let nextId = options.startId ?? 1;
  let lastPaletteName: string | undefined;

  for (let i = 0; i < targetCount; i++) {
    let Species: FishSpeciesClass;
    if (i < tiers.length) {
      const tier = tiers[i]!;
      const tierSpecies = available.filter((s) => s.sizeTier === tier);
      Species = tierSpecies[Math.floor(rng() * tierSpecies.length)]!;
    } else {
      Species = pickWeightedSpecies(layout.width, layout.height, rng);
    }

    const minY = layout.swimTop;
    const maxY = Math.max(minY, layout.swimBottom - Species.fishHeight);
    const laneT = targetCount > 1 ? i / (targetCount - 1) : 0.5;
    const laneJitter = randomRange(rng, -0.1, 0.1);
    const y = clamp(
      minY + (maxY - minY) * clamp(laneT + laneJitter, 0, 1),
      minY,
      maxY,
    );

    const entry = createFishEntry(nextId++, layout.width, layout.height, {
      rng,
      Species,
      y,
      avoidPaletteName: lastPaletteName,
    });
    lastPaletteName = entry.palette.name;
    school.push(entry);
  }

  return school;
}

/**
 * Downscales any fish whose species component no longer fits after a terminal shrink,
 * keeping all fitting fish untouched so their mounted components keep swimming smoothly.
 */
export function refitFishEntriesForTank(
  fish: readonly FishEntry[],
  width: number,
  height: number,
  allocateId: () => number,
): FishEntry[] {
  const available = getAvailableSpecies(width, height);
  const largestFitting = available[available.length - 1]!;
  const layout = getTankLayout(width, height);

  let downscaledCount = 0;
  const next = fish.map((entry) => {
    if (speciesFitsTank(entry.Species, width, height)) {
      return entry;
    }
    downscaledCount++;
    return {
      ...entry,
      id: allocateId(),
      Species: largestFitting,
      initialX: clamp(
        entry.initialX,
        1,
        Math.max(1, layout.width - largestFitting.fishWidth - 1),
      ),
      initialY: clamp(
        entry.initialY,
        layout.swimTop,
        Math.max(layout.swimTop, layout.swimBottom - largestFitting.fishHeight),
      ),
    };
  });

  if (downscaledCount > 0) {
    console.warn(
      `Tank shrunk to ${width}x${height}; downscaled ${downscaledCount} oversized fish to ${largestFitting.speciesName}`,
    );
  }

  return downscaledCount > 0 ? next : [...fish];
}

export interface CreateBubbleOptions {
  x?: number;
  y?: number;
  rng?: () => number;
}

/** Creates a rising bubble descriptor bounded to the swim area. */
export function createBubbleEntry(
  id: number,
  width: number,
  height: number,
  options: CreateBubbleOptions = {},
): BubbleEntry {
  const rng = options.rng ?? Math.random;
  const layout = getTankLayout(width, height);
  const x =
    options.x !== undefined
      ? clamp(options.x, 1, Math.max(1, layout.width - 2))
      : randomRange(rng, 1, Math.max(1, layout.width - 2));
  const startY =
    options.y !== undefined
      ? clamp(
          options.y,
          layout.swimTop,
          Math.max(layout.swimTop, layout.swimBottom - 1),
        )
      : Math.max(layout.swimTop, layout.swimBottom - 1);

  return {
    id,
    x,
    startY,
    speed: randomRange(rng, 2.2, 4.6),
    phase: rng() * Math.PI * 2,
    char: BUBBLE_CHARS[Math.floor(rng() * BUBBLE_CHARS.length)]!,
  };
}

/** Deterministic PRNG seeded by tank size so scenery stays stable across renders. */
function makeSceneryRng(width: number, height: number): () => number {
  let state = ((width * 73856093) ^ (height * 19349663) ^ 0x9e3779b9) >>> 0;
  return () => {
    state = (1664525 * state + 1013904223) >>> 0;
    return state / 0x100000000;
  };
}

/** Generates kelp strands and seabed coral/pebbles scaled to tank dimensions. */
export function generateTankScenery(
  width: number,
  height: number,
  rng: () => number = makeSceneryRng(width, height),
): { seaweed: SeaweedEntry[]; seabed: SeabedFeature[] } {
  const layout = getTankLayout(width, height);
  const seaweed: SeaweedEntry[] = [];
  const seabed: SeabedFeature[] = [];

  if (layout.sandHeight === 0 || layout.width < 12) {
    return { seaweed, seabed };
  }

  if (layout.swimHeight >= 5) {
    const clusterCount = clamp(Math.floor(layout.width / 14), 1, 12);
    const maxKelpHeight = clamp(Math.floor(layout.swimHeight * 0.45), 2, 11);
    const minKelpHeight = Math.min(2, maxKelpHeight);
    let strandId = 1;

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
        seaweed.push({
          id: strandId++,
          x,
          height: Math.round(randomRange(rng, minKelpHeight, maxKelpHeight)),
          phase: rng() * Math.PI * 2,
          swaySpeed: randomRange(rng, 1.1, 2.0),
          color: SEAWEED_COLORS[Math.floor(rng() * SEAWEED_COLORS.length)]!,
        });
      }
    }
  }

  const featureCount = clamp(Math.floor(layout.width / 7), 2, 24);
  const featureChars = ['o', '·', 'Y', 'v', '*', '^'] as const;
  for (let i = 0; i < featureCount; i++) {
    seabed.push({
      x: clamp(
        Math.floor(randomRange(rng, 1, layout.width - 1)),
        1,
        layout.width - 2,
      ),
      char: featureChars[Math.floor(rng() * featureChars.length)]!,
      color:
        SEABED_CORAL_COLORS[Math.floor(rng() * SEABED_CORAL_COLORS.length)]!,
    });
  }

  console.debug(
    `Generated scenery for ${width}x${height} tank (${seaweed.length} kelp strands, ${seabed.length} seabed features)`,
  );

  return { seaweed, seabed };
}

export interface AquariumSignature {
  Element: OpenTUIComponentElement<BoxRenderable>;
  Args: {
    /** Fish component entries to mount inside the tank. */
    fish: readonly FishEntry[];
    /** Active rising bubbles to mount inside the tank. */
    bubbles?: readonly BubbleEntry[];
    /** Tank width in terminal cells. */
    width: number;
    /** Tank height in terminal cells. */
    height: number;
    /** Pause animation ticks for fish, surface waves, seaweed, and bubbles. */
    paused?: boolean;
    /** Optional animation FPS override for mounted fish components. */
    fps?: number;
    /** Called when Yoga lays out a new tank size. */
    onTankResize?: (width: number, height: number) => void;
    /** Called when the user clicks open water in the tank. */
    onTankClick?: (x: number, y: number) => void;
    /** Called when a fish emits a bubble from its mouth. */
    onBubble?: (x: number, y: number) => void;
    /** Called when a bubble reaches the water surface and pops. */
    onBubblePop?: (id: number) => void;
    /** Style props forwarded to the tank container `<Box>`. */
    style?: BoxProps['style'];
  };
}

/**
 * Pure Ember virtual aquarium composing `<WaterBackdrop>`, `<WaterSurface>`,
 * `<Seabed>`, swaying `<Seaweed>` strands, rising `<Bubble>` components, and
 * dynamically invoked fish species components (`<fish.Species />`).
 */
export default class Aquarium extends Component<AquariumSignature> {
  private box: BoxRenderable | null = null;
  private cachedSceneryKey = '';
  private cachedScenery: {
    seaweed: SeaweedEntry[];
    seabed: SeabedFeature[];
  } = { seaweed: [], seabed: [] };

  get layout(): TankLayout {
    return getTankLayout(this.args.width, this.args.height);
  }

  get showSurface(): boolean {
    return this.layout.surfaceRow >= 0;
  }

  get scenery(): { seaweed: SeaweedEntry[]; seabed: SeabedFeature[] } {
    const key = `${this.layout.width}x${this.layout.height}`;
    if (key !== this.cachedSceneryKey) {
      this.cachedSceneryKey = key;
      this.cachedScenery = generateTankScenery(
        this.layout.width,
        this.layout.height,
      );
    }
    return this.cachedScenery;
  }

  captureBox = (box: BoxRenderable) => {
    this.box = box;
    this.reportBoxSize();
  };

  handleResize = () => {
    this.reportBoxSize();
  };

  private reportBoxSize() {
    const box = this.box;
    if (!box || box.isDestroyed) return;
    const width = Math.floor(box.width);
    const height = Math.floor(box.height);
    if (
      width > 0 &&
      height > 0 &&
      (width !== this.args.width || height !== this.args.height)
    ) {
      console.info(
        `Tank resized from ${this.args.width}x${this.args.height} to ${width}x${height}`,
      );
      this.args.onTankResize?.(width, height);
    }
  }

  handleMouseDown = (event: MouseEvent) => {
    const box = this.box;
    if (!box || !this.args.onTankClick) return;
    const localX = Math.floor(event.x - box.x);
    const localY = Math.floor(event.y - box.y);
    this.args.onTankClick(localX, localY);
  };

  handleBubblePop = (id: number) => {
    this.args.onBubblePop?.(id);
  };

  <template>
    <Box
      @ref={{this.captureBox}}
      @position="relative"
      @overflow="hidden"
      @style={{@style}}
      {{on "resize" this.handleResize}}
      {{on "mousedown" this.handleMouseDown}}
      ...attributes
    >
      <WaterBackdrop
        @height={{this.layout.height}}
        @sandHeight={{this.layout.sandHeight}}
      />

      {{#if this.showSurface}}
        <WaterSurface @width={{this.layout.width}} @paused={{@paused}} />
      {{/if}}

      <Seabed
        @width={{this.layout.width}}
        @topRow={{this.layout.swimBottom}}
        @sandHeight={{this.layout.sandHeight}}
        @features={{this.scenery.seabed}}
      />

      {{#each this.scenery.seaweed key="id" as |strand|}}
        <Seaweed
          @x={{strand.x}}
          @height={{strand.height}}
          @bottomRow={{this.layout.swimBottom}}
          @swimTop={{this.layout.swimTop}}
          @color={{strand.color}}
          @phase={{strand.phase}}
          @swaySpeed={{strand.swaySpeed}}
          @paused={{@paused}}
        />
      {{/each}}

      {{#each @bubbles key="id" as |bubble|}}
        <Bubble
          @id={{bubble.id}}
          @x={{bubble.x}}
          @startY={{bubble.startY}}
          @topY={{this.layout.swimTop}}
          @tankWidth={{this.layout.width}}
          @speed={{bubble.speed}}
          @phase={{bubble.phase}}
          @char={{bubble.char}}
          @paused={{@paused}}
          @onPop={{this.handleBubblePop}}
        />
      {{/each}}

      {{#each @fish key="id" as |fish|}}
        <fish.Species
          @palette={{fish.palette}}
          @tankWidth={{this.layout.width}}
          @tankHeight={{this.layout.height}}
          @paused={{@paused}}
          @fps={{@fps}}
          @initialX={{fish.initialX}}
          @initialY={{fish.initialY}}
          @initialDirection={{fish.initialDirection}}
          @layerOffset={{fish.layerOffset}}
          @onBubble={{@onBubble}}
        />
      {{/each}}
    </Box>
  </template>
}
