import {
  Clownfish,
  FISH_PALETTES,
  FISH_SPECIES,
  Minnow,
  NeonDart,
  Puffer,
  ReefKoi,
  RegalTang,
  type FishPalette,
  type FishSpeciesClass,
} from '../aquarium.gts';

/** Number of segments in a stat bar; stats are rated 1 to this. */
export const STAT_MAX = 10;

export interface FighterStat {
  readonly label: string;
  /** Rating from 1 to STAT_MAX. */
  readonly rating: number;
  /** Raw value behind the rating, e.g. "9×3" or "3.8–6.2 c/s". */
  readonly detail: string;
}

/** Gallery lore for a fish species: what its own class doesn't know. */
interface FishLore {
  readonly title: string;
  readonly icon: string;
  readonly signaturePalette: string;
  readonly habitat: string;
  readonly temperament: string;
  readonly special: { readonly name: string; readonly description: string };
  readonly defense: number;
  readonly charm: number;
}

/**
 * One entry on the gallery roster. Only fish for now; scenery (seaweed,
 * bubbles) can join later as another `kind`.
 */
export interface Fighter extends FishLore {
  readonly kind: 'fish';
  readonly id: string;
  readonly name: string;
  readonly Species: FishSpeciesClass;
  readonly sizeTier: FishSpeciesClass['sizeTier'];
  readonly stats: readonly FighterStat[];
  /** Smallest tank (width × swim height) the aquarium spawns this species in. */
  readonly unlocksAt: string;
}

const LORE = new Map<FishSpeciesClass, FishLore>([
  [
    Minnow,
    {
      title: 'The Quicksilver Scout',
      icon: '><((°>',
      signaturePalette: 'lime-damsel',
      habitat: 'Shallow shoals',
      temperament: 'Skittish',
      special: {
        name: 'Shoal Shimmer',
        description: 'Fits in even the tiniest tank.',
      },
      defense: 2,
      charm: 5,
    },
  ],
  [
    NeonDart,
    {
      title: 'The Electric Arrow',
      icon: '>=*°>',
      signaturePalette: 'neon-tetra',
      habitat: 'Blackwater streams',
      temperament: 'Hyper',
      special: {
        name: 'Burst Dash',
        description: 'Cruises, then bolts at 1.55×.',
      },
      defense: 3,
      charm: 7,
    },
  ],
  [
    Clownfish,
    {
      title: 'The Anemone Guardian',
      icon: '>=(  ))°>',
      signaturePalette: 'clownfish',
      habitat: 'Anemone gardens',
      temperament: 'Bold',
      special: {
        name: 'Sting Shield',
        description: 'Nests safely in stinging anemones.',
      },
      defense: 6,
      charm: 10,
    },
  ],
  [
    Puffer,
    {
      title: 'The Spiked Sphere',
      icon: '>=( ~  °>',
      signaturePalette: 'golden-butterfly',
      habitat: 'Lagoon reefs',
      temperament: 'Grumpy',
      special: {
        name: 'Spike Puff',
        description: 'Click it to puff up spiky & slow.',
      },
      defense: 10,
      charm: 8,
    },
  ],
  [
    RegalTang,
    {
      title: 'The Reef Surgeon',
      icon: '|\\=(((°>',
      signaturePalette: 'regal-tang',
      habitat: 'Outer reef slopes',
      temperament: 'Forgetful',
      special: {
        name: 'Scalpel Tail',
        description: 'Hides a blade-sharp tail spine.',
      },
      defense: 7,
      charm: 9,
    },
  ],
  [
    ReefKoi,
    {
      title: 'The Ancient Glider',
      icon: '}<((((°>',
      signaturePalette: 'coral-koi',
      habitat: 'Deep calm pools',
      temperament: 'Serene',
      special: {
        name: 'Long Glide',
        description: 'Glides in only the biggest tanks.',
      },
      defense: 8,
      charm: 9,
    },
  ],
]);

function rate(value: number, max: number): number {
  if (max <= 0) return 1;
  return Math.max(1, Math.min(STAT_MAX, Math.round((value / max) * STAT_MAX)));
}

function formatNumber(n: number): string {
  return Number.isInteger(n) ? String(n) : n.toFixed(1);
}

function cruiseSpeed(Species: FishSpeciesClass): number {
  return (Species.speedRange[0] + Species.speedRange[1]) / 2;
}

/**
 * Builds the roster from the aquarium's species classes. Size, speed and
 * agility are rated against the other species, so adding a species rescales
 * everyone; defense and charm are lore.
 */
export function buildRoster(
  species: readonly FishSpeciesClass[] = FISH_SPECIES,
): Fighter[] {
  // Square root so tiny fish still register next to the koi's 22×7 sprite.
  const sizeScore = (S: FishSpeciesClass) =>
    Math.sqrt(S.fishWidth * S.fishHeight);
  const maxSize = Math.max(...species.map(sizeScore));
  const maxSpeed = Math.max(...species.map(cruiseSpeed));
  const maxTail = Math.max(...species.map((S) => S.tailSpeed));

  return species.map((Species) => {
    const lore = LORE.get(Species);
    if (!lore) {
      throw new Error(`No gallery lore for species "${Species.speciesId}"`);
    }
    const [minSpeed, topSpeed] = Species.speedRange;
    return {
      ...lore,
      kind: 'fish',
      id: Species.speciesId,
      name: Species.speciesName,
      Species,
      sizeTier: Species.sizeTier,
      unlocksAt: `${Species.minTankWidth}×${Species.minSwimHeight}`,
      stats: [
        {
          label: 'SIZE',
          rating: rate(sizeScore(Species), maxSize),
          detail: `${Species.fishWidth}×${Species.fishHeight}`,
        },
        {
          label: 'SPEED',
          rating: rate(cruiseSpeed(Species), maxSpeed),
          detail: `${minSpeed.toFixed(1)}–${topSpeed.toFixed(1)} c/s`,
        },
        {
          label: 'AGILITY',
          rating: rate(Species.tailSpeed, maxTail),
          detail: `${formatNumber(Species.tailSpeed)} flicks/s`,
        },
        { label: 'DEFENSE', rating: lore.defense, detail: '' },
        { label: 'CHARM', rating: lore.charm, detail: '' },
      ],
    };
  });
}

/** Index into FISH_PALETTES of a fighter's default colors. */
export function signaturePaletteIndex(fighter: Fighter): number {
  const index = FISH_PALETTES.findIndex(
    (p) => p.name === fighter.signaturePalette,
  );
  return Math.max(0, index);
}

/** "golden-butterfly" → "Golden Butterfly". */
export function paletteLabel(palette: FishPalette): string {
  return palette.name
    .split('-')
    .map((word) => word.charAt(0).toUpperCase() + word.slice(1))
    .join(' ');
}
