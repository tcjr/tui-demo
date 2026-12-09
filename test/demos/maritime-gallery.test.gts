import assert from 'node:assert/strict';
import test from 'node:test';
import { testRender } from 'opentui-ember/test-utils';
import { FISH_PALETTES, FISH_SPECIES } from '../../src/components/aquarium.gts';
import {
  STAT_MAX,
  buildRoster,
  paletteLabel,
  signaturePaletteIndex,
} from '../../src/components/maritime-gallery/fighters.gts';
import MaritimeGalleryDemo from '../../src/demos/maritime-gallery.gts';

test('roster has a fighter with in-range stats for every aquarium species', () => {
  const roster = buildRoster();
  assert.deepEqual(
    roster.map((f) => f.Species),
    [...FISH_SPECIES],
  );

  for (const fighter of roster) {
    assert.equal(fighter.kind, 'fish');
    assert.ok(
      FISH_PALETTES[signaturePaletteIndex(fighter)]!.name ===
        fighter.signaturePalette,
      `${fighter.name} signature palette exists`,
    );
    for (const stat of fighter.stats) {
      assert.ok(
        stat.rating >= 1 && stat.rating <= STAT_MAX,
        `${fighter.name} ${stat.label} rating ${stat.rating} in range`,
      );
    }
  }

  const rating = (id: string, label: string) =>
    roster.find((f) => f.id === id)!.stats.find((s) => s.label === label)!
      .rating;
  assert.equal(rating('koi', 'SIZE'), STAT_MAX, 'koi is the biggest');
  assert.ok(rating('minnow', 'SPEED') > rating('koi', 'SPEED'));
  assert.equal(paletteLabel(FISH_PALETTES[4]!), 'Golden Butterfly');
});

test('gallery shows the roster and the selected fish in detail', async () => {
  const setup = await testRender(MaritimeGalleryDemo, {
    width: 100,
    height: 30,
  });

  try {
    const press = async (key: string) => {
      setup.mockInput.pressKey(key);
      await setup.settled();
      await setup.renderOnce();
      return setup.captureCharFrame();
    };

    await setup.renderOnce();
    await setup.settled();
    await setup.renderOnce();
    let frame = setup.captureCharFrame();

    assert.match(frame, /Maritime Gallery/);
    assert.match(frame, /6 fighters/);
    for (const name of ['Minnow', 'Neon Dart', 'Clownfish', 'Reef Koi']) {
      assert.match(frame, new RegExp(name));
    }
    assert.match(frame, /▶ Minnow/);
    assert.match(frame, /MINNOW\s+TINY/);
    assert.match(frame, /SPEED\s+█+░*\s+5\.5–9\.0 c\/s/);
    assert.match(frame, /Shoal Shimmer/);
    // The minnow swims on the stage, between surface waves and sand.
    assert.match(frame, /[~≈∼]/);
    assert.match(frame, /[░▒]{4}/);
    assert.match(frame, /><\(\(°>|<°\)\)></);

    await press('ARROW_DOWN');
    await press('ARROW_DOWN');
    frame = await press('ARROW_DOWN');
    assert.match(frame, /▶ Puffer/);
    assert.match(frame, /PUFFER\s+SMALL/);
    assert.match(frame, /Spike Puff/);
    assert.match(frame, /Golden Butterfly ▶ 5\/10/);

    frame = await press('ARROW_RIGHT');
    assert.match(frame, /Electric Orchid ▶ 6\/10/);
    frame = await press('h');
    assert.match(frame, /Golden Butterfly ▶ 5\/10/);

    frame = await press('RETURN');
    assert.match(frame, /READY!/);
    frame = await press('RETURN');
    assert.doesNotMatch(frame, /READY!/);

    await press('RETURN');
    frame = await press('k');
    assert.match(frame, /▶ Clownfish/);
    assert.doesNotMatch(frame, /READY!/, 'moving clears the lock-in');
  } finally {
    await setup.dispose();
  }
});

test('gallery drops raw stat numbers on narrow terminals', async () => {
  const setup = await testRender(MaritimeGalleryDemo, {
    width: 80,
    height: 23,
  });

  try {
    await setup.renderOnce();
    await setup.settled();
    await setup.renderOnce();
    const frame = setup.captureCharFrame();
    assert.match(frame, /SIZE\s+█+░*/);
    assert.doesNotMatch(frame, /c\/s/);
    assert.match(frame, /COLORS\s+◀ Lime Damsel ▶/);
  } finally {
    await setup.dispose();
  }
});
