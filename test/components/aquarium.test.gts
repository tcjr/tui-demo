import assert from 'node:assert/strict';
import test from 'node:test';
import { ManualClock } from '@opentui/core/testing';
import { testRender } from 'opentui-ember/test-utils';
import Aquarium, {
  FISH_SPECIES,
  MAX_FISH,
  addFishToState,
  createAquariumState,
  createFish,
  defaultFishCountForTank,
  getAvailableSizeTiers,
  getTankLayout,
  mirrorSpriteLine,
  removeFishFromState,
  resizeAquariumState,
  stepAquariumState,
} from '../../src/components/aquarium.gts';

function makeDeterministicRng(seed = 42): () => number {
  let state = seed >>> 0;
  return () => {
    state = (1664525 * state + 1013904223) >>> 0;
    return state / 0x100000000;
  };
}

test('mirrorSpriteLine reverses strings and flips directional glyphs', () => {
  assert.equal(mirrorSpriteLine('><((°>'), '<°))><');
  assert.equal(mirrorSpriteLine('>=(  ))°>'), '<°((  )=<');
  assert.equal(mirrorSpriteLine("   `-^-' "), " `-^-'   ");
  assert.equal(mirrorSpriteLine('|\\ /'), '\\ /|');
});

test('all fish species have consistent sprite and mask dimensions', () => {
  for (const species of FISH_SPECIES) {
    assert.ok(species.width > 0, `${species.id} has width > 0`);
    assert.ok(species.height > 0, `${species.id} has height > 0`);

    for (const frame of [...species.rightFrames, ...species.leftFrames]) {
      assert.equal(
        frame.length,
        species.height,
        `${species.id} frame matches height`,
      );
      for (const line of frame) {
        assert.equal(
          line.length,
          species.width,
          `${species.id} frame line "${line}" matches width ${species.width}`,
        );
      }
    }

    for (const mask of [species.rightMask, species.leftMask]) {
      assert.equal(mask.length, species.height, `${species.id} mask height`);
      for (const line of mask) {
        assert.equal(line.length, species.width, `${species.id} mask width`);
      }
    }
  }
});

test('available fish sizes and default population scale with screen real estate', () => {
  assert.deepEqual(getAvailableSizeTiers(22, 8), ['tiny']);
  assert.deepEqual(getAvailableSizeTiers(40, 12), ['tiny', 'small']);
  assert.deepEqual(getAvailableSizeTiers(64, 18), ['tiny', 'small', 'medium']);
  assert.deepEqual(getAvailableSizeTiers(100, 30), [
    'tiny',
    'small',
    'medium',
    'large',
  ]);

  const smallCount = defaultFishCountForTank(40, 12);
  const largeCount = defaultFishCountForTank(120, 36);
  assert.ok(
    largeCount > smallCount,
    `expected more default fish on larger screen (${largeCount} > ${smallCount})`,
  );
});

test('stepAquariumState moves fish smoothly back and forth and bounces off walls', () => {
  const rng = makeDeterministicRng(7);
  const state = createAquariumState(40, 16, { fishCount: 0, rng });
  const tiny = FISH_SPECIES[0]!;
  const fish = createFish(1, 40, 16, {
    rng,
    species: tiny,
    x: 31,
    y: 5,
    direction: 1,
  });
  fish.speed = 6;
  state.fish.push(fish);

  const maxX = 40 - tiny.width - 1;

  // Advance rightward until hitting the right wall and reversing direction.
  stepAquariumState(state, 0.2, rng);
  assert.ok(fish.x > 31, 'fish moved right');
  assert.equal(fish.direction, 1);

  for (let i = 0; i < 6; i++) {
    stepAquariumState(state, 0.2, rng);
  }
  assert.equal(fish.direction, -1, 'fish turned around at right tank edge');
  assert.ok(fish.x <= maxX, 'fish stayed within right tank bound');

  // Swim all the way to the left edge and verify it bounces back right.
  for (let i = 0; i < 40; i++) {
    stepAquariumState(state, 0.2, rng);
  }
  assert.equal(fish.direction, 1, 'fish turned around at left tank edge');
  assert.ok(fish.x >= 1, 'fish stayed within left tank bound');
});

test('addFishToState and removeFishFromState manage fish count up to MAX_FISH', () => {
  const rng = makeDeterministicRng(13);
  const state = createAquariumState(80, 24, { fishCount: 2, rng });
  assert.equal(state.fish.length, 2);

  const added = addFishToState(state, { rng });
  assert.ok(added);
  assert.equal(state.fish.length, 3);

  const removed = removeFishFromState(state);
  assert.equal(removed?.id, added.id);
  assert.equal(state.fish.length, 2);

  while (state.fish.length < MAX_FISH) {
    assert.ok(addFishToState(state, { rng }));
  }
  assert.equal(addFishToState(state, { rng }), null);
  assert.equal(state.fish.length, MAX_FISH);
});

test('resizeAquariumState clamps positions and downscales oversized fish on small screens', () => {
  const rng = makeDeterministicRng(99);
  const state = createAquariumState(100, 30, { fishCount: 0, rng });
  const large = FISH_SPECIES.find((s) => s.size === 'large')!;
  const fish = createFish(1, 100, 30, {
    rng,
    species: large,
    x: 70,
    y: 18,
    direction: 1,
  });
  state.fish.push(fish);

  resizeAquariumState(state, 20, 8, rng);

  const layout = getTankLayout(20, 8);
  assert.equal(fish.species.size, 'tiny', 'oversized fish downscaled to fit');
  assert.ok(fish.x >= 1 && fish.x <= layout.width - fish.species.width - 1);
  assert.ok(
    fish.y >= layout.swimTop &&
      fish.y <= layout.swimBottom - fish.species.height,
  );
});

test('Aquarium component renders ocean scene and animates fish over time', async () => {
  const rng = makeDeterministicRng(21);
  const state = createAquariumState(60, 16, { fishCount: 0, rng });
  const small = FISH_SPECIES.find((s) => s.id === 'clownfish')!;
  const fish = createFish(1, 60, 16, {
    rng,
    species: small,
    x: 6,
    y: 5,
    direction: 1,
  });
  fish.speed = 8;
  state.fish.push(fish);

  const clock = new ManualClock();
  const Harness = <template>
    <Aquarium
      @state={{state}}
      @fps={{20}}
      @style={{hash width="100%" height="100%"}}
    />
  </template>;

  const setup = await testRender(Harness, { width: 60, height: 16, clock });

  try {
    await setup.renderOnce();
    const initialFrame = setup.captureCharFrame();
    const initialX = fish.x;

    // Water surface waves, fish eye, and sandy floor are rendered.
    assert.match(initialFrame, /[~≈∼]/);
    assert.match(initialFrame, /°/);
    assert.match(initialFrame, /[░▒]/);

    clock.advance(500);
    await setup.settled();
    await setup.renderOnce();
    const laterFrame = setup.captureCharFrame();

    assert.ok(fish.x > initialX, 'fish advanced horizontally on clock tick');
    assert.notEqual(
      laterFrame,
      initialFrame,
      'rendered aquarium frame updates as fish swim',
    );
  } finally {
    await setup.dispose();
  }
});
