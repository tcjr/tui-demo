import assert from 'node:assert/strict';
import test from 'node:test';
import { testRender } from 'opentui-ember/test-utils';
import QrFun from '../src/demos/qr-fun.gts';

test('renders a QR code with its URL below', async () => {
  const setup = await testRender(QrFun, { width: 80, height: 50 });

  try {
    await setup.renderOnce();
    const frame = setup.captureCharFrame();
    assert.match(frame, /https:\/\/emberjs\.com/);

    // The code itself is drawn above the URL; just check it's not blank.
    const above = frame.slice(0, frame.indexOf('https://'));
    assert.ok(above.trim().length > 0, 'something is drawn for the QR code');
  } finally {
    await setup.dispose();
  }
});
