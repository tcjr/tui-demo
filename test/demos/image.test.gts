import assert from 'node:assert/strict';
import test from 'node:test';
import { ImageRenderable, type BaseRenderable } from '@opentui/core';
import { testRender } from 'opentui-ember/test-utils';
import ImageDemo from '../../src/demos/image.gts';

function findImageRenderable(node: BaseRenderable): ImageRenderable | null {
  if (node instanceof ImageRenderable) return node;
  for (const child of node.getChildren()) {
    const match = findImageRenderable(child);
    if (match) return match;
  }
  return null;
}

async function waitForImageLoad(
  setup: Awaited<ReturnType<typeof testRender>>,
): Promise<ImageRenderable> {
  await setup.settled();
  await setup.renderOnce();
  const image = findImageRenderable(setup.renderer.root);
  assert.ok(image, 'expected an ImageRenderable in the render tree');
  await image.loadPromise;
  await setup.settled();
  await setup.renderOnce();
  return image;
}

test('loads and renders the bundled PNG image with metadata', async () => {
  const setup = await testRender(ImageDemo, { width: 80, height: 28 });

  try {
    const image = await waitForImageLoad(setup);
    assert.equal(image.image?.width, 320);
    assert.equal(image.image?.height, 240);

    const frame = setup.captureCharFrame();
    assert.match(frame, /Image/);
    assert.match(frame, /Campfire \(campfire\.png\)/);
    assert.match(frame, /PNG · 320×240/);
    assert.match(frame, /fit \(fit\)/);
    assert.match(frame, /protocol \(auto \(blocks\)\)/);
    // Half-block glyphs should be rendered inside the frame under blocks protocol.
    assert.match(frame, /[▀▄█]/);
  } finally {
    await setup.dispose();
  }
});

test('keyboard controls switch between PNG and JPEG and cycle fit and protocol', async () => {
  const setup = await testRender(ImageDemo, { width: 80, height: 28 });

  try {
    await waitForImageLoad(setup);

    // Switch to JPEG sample
    setup.mockInput.pressKey('l');
    const jpegImage = await waitForImageLoad(setup);
    assert.equal(jpegImage.image?.width, 400);
    assert.equal(jpegImage.image?.height, 225);

    let frame = setup.captureCharFrame();
    assert.match(frame, /Mountain Sunset \(sunset\.jpg\)/);
    assert.match(frame, /JPEG · 400×225/);

    // Switch back to PNG sample
    setup.mockInput.pressKey('h');
    await waitForImageLoad(setup);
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
