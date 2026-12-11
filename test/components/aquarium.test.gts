import assert from 'node:assert/strict';
import test from 'node:test';
import { ManualClock } from '@opentui/core/testing';
import { testRender } from 'opentui-ember/test-utils';
import Aquarium, {
  Clownfish,
  FISH_PALETTES,
  FISH_SPECIES,
  Minnow,
  NeonDart,
  Puffer,
  ReefKoi,
  RegalTang,
  createBubbleEntry,
  createFishEntry,
  defaultFishCountForTank,
  getAvailableSizeTiers,
  refitFishEntriesForTank,
  type FishSpeciesClass,
} from '../../src/components/aquarium.gts';
import Bubble from '../../src/components/aquarium/bubble.gts';
import WaterSurface from '../../src/components/aquarium/water-surface.gts';

function makeDeterministicRng(seed = 42): () => number {
  let state = seed >>> 0;
  return () => {
    state = (1664525 * state + 1013904223) >>> 0;
    return state / 0x100000000;
  };
}

test('available fish species and default population scale with screen real estate', () => {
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

test('refitFishEntriesForTank downscales oversized species when tank shrinks', () => {
  const rng = makeDeterministicRng(17);
  const koiEntry = createFishEntry(1, 100, 30, {
    rng,
    Species: ReefKoi,
    x: 60,
    y: 12,
  });
  const minnowEntry = createFishEntry(2, 100, 30, {
    rng,
    Species: Minnow,
    x: 10,
    y: 4,
  });

  let nextId = 10;
  const refit = refitFishEntriesForTank([koiEntry, minnowEntry], 20, 8, () => {
    return nextId++;
  });

  assert.equal(refit[0]!.Species.sizeTier, 'tiny');
  assert.notEqual(refit[0]!.id, koiEntry.id, 'downscaled entry gets new id');
  assert.equal(refit[1]!.id, minnowEntry.id, 'fitting minnow stays untouched');
  assert.equal(refit[1]!.Species, Minnow);
});

function extractSpriteRows(frame: string, leftCol: number): string[] {
  return frame
    .split('\n')
    .filter((line) => line.trim().length > 0)
    .map((line) => line.slice(leftCol).trimEnd());
}

const EXPECTED_FISH_SPRITES = new Map<
  (typeof FISH_SPECIES)[number],
  { right: string[]; left: string[] }
>([
  [
    Minnow,
    {
      right: ['><((°>'],
      left: ['<°))><'],
    },
  ],
  [
    NeonDart,
    {
      right: ['>=*°>'],
      left: ['<°*=<'],
    },
  ],
  [
    Clownfish,
    {
      right: ['   _.--.', '>=(  ))°>', "   `-^-'"],
      left: [' .--._', '<°((  )=<', " `-^-'"],
    },
  ],
  [
    Puffer,
    {
      right: ['   .---.', '>=( ~  °>', "   `---'"],
      left: [' .---.', '<°  ~ )=<', " `---'"],
    },
  ],
  [
    RegalTang,
    {
      right: [
        '      _.-._',
        '  |\\ /  )))`.',
        '  | X   ))) °>',
        "  |/ \\  ))).'",
        "      `-^-'",
      ],
      left: [
        '    _.-._',
        "  .'(((  \\ /|",
        ' <° (((   X |',
        '  `.(((  / \\|',
        "    `-^-'",
      ],
    },
  ],
  [
    ReefKoi,
    {
      right: [
        '          ___',
        "      _.-'   `-._",
        "|\\  .'   )))     `.",
        '| \\/    )))))   °  \\',
        '| /\\    )))))    __/',
        "|/  `._  )))   .'",
        "       `-.__.-'",
      ],
      left: [
        '         ___',
        "     _.-'   `-._",
        "   .'     (((   `.  /|",
        '  /  °   (((((    \\/ |',
        '  \\__    (((((    /\\ |',
        "     `.   (((  _.'  \\|",
        "       `-.__.-'",
      ],
    },
  ],
]);

test('every fish species component renders exact whitespace-preserved sprites in both orientations', async () => {
  const palette = FISH_PALETTES[0]!;
  const initialX = 10;

  for (const Species of FISH_SPECIES) {
    const expected = EXPECTED_FISH_SPRITES.get(Species);
    assert.ok(expected, `missing expected sprite for ${Species.speciesName}`);

    for (const direction of [1, -1] as const) {
      const Harness = <template>
        <Species
          @palette={{palette}}
          @tankWidth={{80}}
          @tankHeight={{24}}
          @initialX={{initialX}}
          @initialY={{5}}
          @initialDirection={{direction}}
          @paused={{true}}
        />
      </template>;

      const setup = await testRender(Harness, { width: 80, height: 24 });
      try {
        await setup.renderOnce();
        const rows = extractSpriteRows(setup.captureCharFrame(), initialX);
        assert.deepEqual(
          rows,
          direction === 1 ? expected.right : expected.left,
          `${Species.speciesName} (dir=${direction}) preserves spaces and alignment`,
        );
      } finally {
        await setup.dispose();
      }
    }
  }
});

test('RegalTang and ReefKoi preserve leading tail spaces on alternate tail frames', async () => {
  const palette = FISH_PALETTES[0]!;
  const initialX = 10;

  const cases: { Species: FishSpeciesClass; expectedAltRight: string[] }[] = [
    {
      Species: RegalTang,
      expectedAltRight: [
        '      _.-._',
        '  (\\ /  )))`.',
        '   )X   ))) °>',
        "  (/ \\  ))).'",
        "      `-^-'",
      ],
    },
    {
      Species: ReefKoi,
      expectedAltRight: [
        '          ___',
        "      _.-'   `-._",
        "(\\  .'   )))     `.",
        ' )\\/    )))))   °  \\',
        ' )/\\    )))))    __/',
        "(/  `._  )))   .'",
        "       `-.__.-'",
      ],
    },
  ];

  for (const { Species, expectedAltRight } of cases) {
    const clock = new ManualClock();
    const Harness = <template>
      <Species
        @palette={{palette}}
        @tankWidth={{80}}
        @tankHeight={{24}}
        @initialX={{initialX}}
        @initialY={{5}}
        @initialDirection={{1}}
        @speed={{0}}
        @fps={{20}}
      />
    </template>;

    const setup = await testRender(Harness, { width: 80, height: 24, clock });
    try {
      await setup.renderOnce();
      const initialRows = extractSpriteRows(setup.captureCharFrame(), initialX);

      let altRows: string[] | undefined;
      for (let i = 0; i < 40; i++) {
        clock.advance(50);
        await setup.settled();
        await setup.renderOnce();
        const candidate = extractSpriteRows(setup.captureCharFrame(), initialX);
        if (candidate.join('\n') !== initialRows.join('\n')) {
          altRows = candidate;
          break;
        }
      }

      assert.deepEqual(
        altRows,
        expectedAltRight,
        `${Species.speciesName} keeps leading tail spaces aligned on alt frame`,
      );
    } finally {
      await setup.dispose();
    }
  }
});

test('WaterSurface preserves leading and trailing spaces across all wave shifts', async () => {
  const clock = new ManualClock();
  const Harness = <template><WaterSurface @width={{16}} /></template>;

  const setup = await testRender(Harness, { width: 16, height: 2, clock });
  const pattern = '~≈∼~ ~∼≈';

  try {
    for (let shift = 0; shift < pattern.length; shift++) {
      await setup.renderOnce();
      const line = setup.captureCharFrame().split('\n')[0]!;
      const expected = Array.from(
        { length: 16 },
        (_, col) => pattern[(col + shift) % pattern.length],
      ).join('');
      assert.equal(
        line,
        expected,
        `wave row matches exact pattern at shift=${shift}`,
      );

      // WaterSurface ticks at 3 fps (~333ms per frame).
      clock.advance(340);
      await setup.settled();
    }
  } finally {
    await setup.dispose();
  }
});

test('fish component glides horizontally and flips direction at tank edges', async () => {
  const palette = FISH_PALETTES[1]!;
  const clock = new ManualClock();

  const Harness = <template>
    <Clownfish
      @palette={{palette}}
      @tankWidth={{30}}
      @tankHeight={{14}}
      @initialX={{18}}
      @initialY={{5}}
      @initialDirection={{1}}
      @speed={{12}}
      @fps={{20}}
    />
  </template>;

  const setup = await testRender(Harness, { width: 30, height: 14, clock });

  try {
    await setup.renderOnce();
    const initialFrame = setup.captureCharFrame();
    assert.match(initialFrame, /°>/, 'starts facing right');

    // Advance enough for Clownfish to reach the right edge and turn around.
    clock.advance(600);
    await setup.settled();
    await setup.renderOnce();
    const turnedFrame = setup.captureCharFrame();
    assert.match(turnedFrame, /<°/, 'flipped to face left at right wall');
  } finally {
    await setup.dispose();
  }
});

test('Puffer component puffs up spiky when clicked and deflates over time', async () => {
  const palette = FISH_PALETTES[4]!;
  const clock = new ManualClock();

  const Harness = <template>
    <Puffer
      @palette={{palette}}
      @tankWidth={{40}}
      @tankHeight={{14}}
      @initialX={{10}}
      @initialY={{5}}
      @initialDirection={{1}}
      @speed={{0}}
      @fps={{20}}
    />
  </template>;

  const setup = await testRender(Harness, { width: 40, height: 14, clock });

  try {
    await setup.renderOnce();
    const beforeClick = setup.captureCharFrame();
    assert.doesNotMatch(beforeClick, /\*\.---\.\*/);

    // Click right on the pufferfish body.
    await setup.mockMouse.click(14, 6);
    await setup.settled();
    await setup.renderOnce();
    const puffedFrame = setup.captureCharFrame();
    assert.match(
      puffedFrame,
      /\*\.---\.\*/,
      'puffer displays spiky silhouette',
    );

    // Advance past the puff duration in frame steps so it deflates back to normal.
    for (let i = 0; i < 18; i++) {
      clock.advance(100);
      await setup.renderOnce();
      await setup.settled();
    }
    await setup.renderOnce();
    const deflatedFrame = setup.captureCharFrame();
    assert.doesNotMatch(deflatedFrame, /\*\.---\.\*/);
  } finally {
    await setup.dispose();
  }
});

test('Bubble component rises toward the surface and invokes onPop', async () => {
  const clock = new ManualClock();
  const poppedIds: number[] = [];
  const handlePop = (id: number) => {
    poppedIds.push(id);
  };

  const Harness = <template>
    <Bubble
      @id={{42}}
      @x={{10}}
      @startY={{3}}
      @topY={{1}}
      @tankWidth={{30}}
      @speed={{6}}
      @phase={{0}}
      @char="○"
      @onPop={{handlePop}}
    />
  </template>;

  const setup = await testRender(Harness, { width: 30, height: 10, clock });

  try {
    await setup.renderOnce();
    assert.match(setup.captureCharFrame(), /○/);

    for (let i = 0; i < 8; i++) {
      clock.advance(100);
      await setup.renderOnce();
      await setup.settled();
    }
    assert.deepEqual(poppedIds, [42]);
  } finally {
    await setup.dispose();
  }
});

test('Aquarium composes scenery and dynamic fish species components and animates', async () => {
  const rng = makeDeterministicRng(21);
  const fish = [
    createFishEntry(1, 60, 16, {
      rng,
      Species: NeonDart,
      x: 5,
      y: 3,
      direction: 1,
    }),
    createFishEntry(2, 60, 16, {
      rng,
      Species: RegalTang,
      x: 24,
      y: 6,
      direction: -1,
    }),
  ];
  const bubbles = [createBubbleEntry(1, 60, 16, { rng, x: 15, y: 10 })];

  const clock = new ManualClock();
  const Harness = <template>
    <Aquarium
      @fish={{fish}}
      @bubbles={{bubbles}}
      @width={{60}}
      @height={{16}}
      @fps={{20}}
      @style={{hash width="100%" height="100%"}}
    />
  </template>;

  const setup = await testRender(Harness, { width: 60, height: 16, clock });

  try {
    await setup.renderOnce();
    const initialFrame = setup.captureCharFrame();

    // Water surface waves, fish eyes, and sandy floor are rendered.
    assert.match(initialFrame, /[~≈∼]/);
    assert.match(initialFrame, /°/);
    assert.match(initialFrame, /[░▒]/);

    clock.advance(600);
    await setup.settled();
    await setup.renderOnce();
    const laterFrame = setup.captureCharFrame();

    assert.notEqual(
      laterFrame,
      initialFrame,
      'rendered aquarium frame updates as fish and scenery animate',
    );
  } finally {
    await setup.dispose();
  }
});
