import {
  SIZE_TIER_ORDER,
  clamp,
  getTankLayout,
  type FishSizeTier,
  type FishSpeciesClass,
} from '../types.gts';
import Clownfish from './clownfish.gts';
import Minnow from './minnow.gts';
import NeonDart from './neon-dart.gts';
import Puffer from './puffer.gts';
import ReefKoi from './reef-koi.gts';
import RegalTang from './regal-tang.gts';

export { Clownfish, Minnow, NeonDart, Puffer, ReefKoi, RegalTang };

export const FISH_SPECIES: readonly FishSpeciesClass[] = [
  Minnow,
  NeonDart,
  Clownfish,
  Puffer,
  RegalTang,
  ReefKoi,
];

/** Checks whether a fish species component fits comfortably in the given tank size. */
export function speciesFitsTank(
  Species: FishSpeciesClass,
  width: number,
  height: number,
): boolean {
  const layout = getTankLayout(width, height);
  return (
    layout.width >= Species.minTankWidth &&
    layout.swimHeight >= Species.minSwimHeight &&
    Species.fishWidth <= Math.max(1, layout.width - 2) &&
    Species.fishHeight <= layout.swimHeight
  );
}

/** Returns all fish species component classes that fit the current tank dimensions. */
export function getAvailableSpecies(
  width: number,
  height: number,
): FishSpeciesClass[] {
  const fitting = FISH_SPECIES.filter((Species) =>
    speciesFitsTank(Species, width, height),
  );
  return fitting.length > 0 ? fitting : [Minnow];
}

/** Returns the distinct fish size tiers unlocked for the given tank dimensions. */
export function getAvailableSizeTiers(
  width: number,
  height: number,
): FishSizeTier[] {
  const available = new Set(
    getAvailableSpecies(width, height).map((Species) => Species.sizeTier),
  );
  return SIZE_TIER_ORDER.filter((tier) => available.has(tier));
}

/** Picks a species component class weighted toward larger tiers on bigger screens. */
export function pickWeightedSpecies(
  width: number,
  height: number,
  rng: () => number = Math.random,
): FishSpeciesClass {
  const available = getAvailableSpecies(width, height);
  if (available.length === 1) return available[0]!;

  const area = width * height;
  const largeBias = clamp((area - 1400) / 3000, 0, 1);

  const weights = available.map((Species) => {
    switch (Species.sizeTier) {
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
