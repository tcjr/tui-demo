import assert from 'node:assert/strict';
import { describe, test } from 'node:test';
import {
  createCappyFillFrames,
  createCappyFrames,
  createSplitFrames,
} from '../../src/components/spinner.gts';

/** No two neighboring frames are the same, including last → first on loop. */
function assertNoStutter(frames: string[]) {
  frames.forEach((frame, i) => {
    const next = frames[(i + 1) % frames.length];
    if (frames.length > 1) {
      assert.notEqual(frame, next, `frame ${i} repeats on the next tick`);
    }
  });
}

describe('createSplitFrames', () => {
  test('starts with the input and keeps every frame the same width', () => {
    const frames = createSplitFrames('Loading   ');
    assert.equal(frames[0], 'Loading   ');
    for (const frame of frames) assert.equal(frame.length, 10);
  });

  test('every frame contains the same letters in the same order', () => {
    for (const frame of createSplitFrames('Hello  ')) {
      assert.equal(frame.replaceAll(' ', ''), 'Hello');
    }
  });

  test('the gap ends up at the front of the word', () => {
    assert.ok(createSplitFrames('abc  ').includes('  abc'));
  });

  test('plays forward then backward', () => {
    const frames = createSplitFrames('Loading   ');
    assert.deepEqual(frames, frames.toReversed());
  });

  test('a word with no trailing spaces never changes', () => {
    assert.deepEqual(new Set(createSplitFrames('static')), new Set(['static']));
  });
});

describe('createCappyFrames', () => {
  test('produces the classic "wait" frames', () => {
    assert.deepEqual(createCappyFrames('wait'), [
      'wait',
      'Wait',
      'wAit',
      'waIt',
      'waiT',
    ]);
  });

  test('every frame is the same word, ignoring case', () => {
    for (const frame of createCappyFrames('Now Loading')) {
      assert.equal(frame.toLowerCase(), 'now loading');
    }
  });

  test('capitalizes at most one character per frame', () => {
    for (const frame of createCappyFrames('spinner')) {
      const upper = [...frame].filter((c) => c !== c.toLowerCase());
      assert.ok(upper.length <= 1, `"${frame}" has more than one capital`);
    }
  });
});

describe('createCappyFillFrames', () => {
  test('fills up with capitals, then drains them in the same order', () => {
    assert.deepEqual(createCappyFillFrames('wait'), [
      'wait',
      'Wait',
      'WAit',
      'WAIt',
      'WAIT',
      'wAIT',
      'waIT',
      'waiT',
    ]);
  });

  test('reaches all uppercase and loops without a repeated frame', () => {
    const frames = createCappyFillFrames('now loading');
    assert.ok(frames.includes('NOW LOADING'));
    assertNoStutter(frames);
  });

  test('text with no letters still yields a frame', () => {
    assert.deepEqual(createCappyFillFrames('...'), ['...']);
  });
});
