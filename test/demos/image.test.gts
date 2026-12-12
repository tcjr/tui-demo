import assert from 'node:assert/strict';
import test from 'node:test';
import { ImageRenderable, type BaseRenderable } from '@opentui/core';
import { testRender } from 'opentui-ember/test-utils';
import ImageDemo, { IMAGE_SIZES } from '../../src/demos/image.gts';

function findImageRenderables(node: BaseRenderable): ImageRenderable[] {
  const matches: ImageRenderable[] = [];
  if (node instanceof ImageRenderable) matches.push(node);
  for (const child of node.getChildren()) {
    matches.push(...findImageRenderables(child));
  }
  return matches;
}

async function waitForImagesLoad(
  setup: Awaited<ReturnType<typeof testRender>>,
): Promise<ImageRenderable[]> {
  await setup.settled();
  await setup.renderOnce();
  const images = findImageRenderables(setup.renderer.root);
  assert.equal(
    images.length,
    IMAGE_SIZES.length,
    `expected ${IMAGE_SIZES.length} ImageRenderables in the render tree`,
  );
  await Promise.all(images.map((image) => image.loadPromise));
  await setup.settled();
  await setup.renderOnce();
  return images;
}

test('loads and renders the bundled PNG image across all sizes with metadata', async () => {
  const setup = await testRender(ImageDemo, { width: 84, height: 46 });

  try {
    const images = await waitForImagesLoad(setup);

    for (let i = 0; i < IMAGE_SIZES.length; i++) {
      const size = IMAGE_SIZES[i]!;
      const image = images[i]!;
      assert.equal(image.image?.width, 320);
      assert.equal(image.image?.height, 240);
      assert.equal(image.width, size.width);
      assert.equal(image.height, size.height);
    }

    const frame = setup.captureCharFrame();
    assert.match(frame, /Image/);
    assert.match(frame, /Campfire \(campfire\.png\)/);
    assert.match(frame, /PNG · 320×240/);
    assert.match(frame, /fit \(fit\)/);
    assert.match(frame, /protocol \(auto \(blocks\)\)/);
    assert.match(frame, /Thumbnail 12×4/);
    assert.match(frame, /Small 22×8/);
    assert.match(frame, /Medium 34×12/);
    assert.match(frame, /Large 60×20/);
    // Half-block / quadrant glyphs should be rendered inside the frames under blocks protocol.
    assert.match(frame, /[▀▄█]/);
  } finally {
    await setup.dispose();
  }
});

test('keyboard controls switch between PNG and JPEG and cycle fit and protocol', async () => {
  const setup = await testRender(ImageDemo, { width: 84, height: 46 });

  try {
    await waitForImagesLoad(setup);

    // Switch to JPEG sample
    setup.mockInput.pressKey('l');
    const jpegImages = await waitForImagesLoad(setup);
    for (const image of jpegImages) {
      assert.equal(image.image?.width, 400);
      assert.equal(image.image?.height, 225);
    }

    let frame = setup.captureCharFrame();
    assert.match(frame, /Mountain Sunset \(sunset\.jpg\)/);
    assert.match(frame, /JPEG · 400×225/);

    // Switch back to PNG sample
    setup.mockInput.pressKey('h');
    await waitForImagesLoad(setup);
    frame = setup.captureCharFrame();
    assert.match(frame, /Campfire \(campfire\.png\)/);
    assert.match(frame, /PNG · 320×240/);

    // Cycle fit: fit -> cover -> fill -> fit
    const press = async (key: string) => {
      setup.mockInput.pressKey(key);
      await setup.settled();
      await setup.renderOnce();
      return setup.captureCharFrame();
    };

    frame = await press('f');
    assert.match(frame, /fit \(cover\)/);

    frame = await press('f');
    assert.match(frame, /fit \(fill\)/);

    frame = await press('f');
    assert.match(frame, /fit \(fit\)/);

    // Cycle protocol: auto -> kitty -> sixel -> blocks -> auto
    frame = await press('p');
    assert.match(frame, /protocol \(kitty\)/);

    frame = await press('p');
    assert.match(frame, /protocol \(sixel\)/);

    frame = await press('p');
    assert.match(frame, /protocol \(blocks\)/);

    frame = await press('p');
    assert.match(frame, /protocol \(auto \(blocks\)\)/);
  } finally {
    await setup.dispose();
  }
});
