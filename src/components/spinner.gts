import type Owner from '@ember/owner';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import spinners, { type SpinnerName } from 'cli-spinners';
import { Text, onAnimationTick } from 'opentui-ember';

/**
 * Generates "split" spinner frames: the trailing spaces travel leftward
 * through the word one letter at a time, then the animation plays in reverse.
 *
 *   createSplitFrames('Loading   ') // ['Loading   ', 'Loadin g  ', ...]
 */
export function createSplitFrames(text: string): string[] {
  const word = text.trimEnd();
  const gap = text.length - word.length;
  const forward = [text];

  for (let i = word.length - 1; i >= 0; i--) {
    const before = word.slice(0, i);
    const letter = word[i];
    const after = word.slice(i + 1);
    for (let k = 1; k <= gap; k++) {
      forward.push(
        before + ' '.repeat(k) + letter + ' '.repeat(gap - k) + after,
      );
    }
  }

  return [...forward, ...forward.toReversed()];
}

/**
 * Generates "cappy" spinner frames: the word in lowercase, followed by one
 * frame per letter with just that letter capitalized.
 *
 *   createCappyFrames('wait') // ['wait', 'Wait', 'wAit', 'waIt', 'waiT']
 */
export function createCappyFrames(text: string): string[] {
  const lower = text.toLowerCase();
  const frames = [lower];

  for (let i = 0; i < lower.length; i++) {
    frames.push(
      lower.slice(0, i) + lower[i]!.toUpperCase() + lower.slice(i + 1),
    );
  }

  return frames;
}

/**
 * Generates "cappy fill" spinner frames: starting from lowercase, capitalize
 * the letters one at a time (keeping earlier ones capitalized) until the whole
 * word is uppercase, then lowercase them one at a time in the same order.
 * Characters without case (like spaces) are skipped so no frame repeats.
 *
 *   createCappyFillFrames('wait')
 *   // ['wait', 'Wait', 'WAit', 'WAIt', 'WAIT', 'wAIT', 'waIT', 'waiT']
 */
export function createCappyFillFrames(text: string): string[] {
  const chars = text.toLowerCase().split('');
  const frames = [chars.join('')];

  for (const toUpper of [true, false]) {
    for (let i = 0; i < chars.length; i++) {
      const c = chars[i]!;
      const next = toUpper ? c.toUpperCase() : c.toLowerCase();
      if (next === c) continue;
      chars[i] = next;
      frames.push(chars.join(''));
    }
  }

  // The last frame would be all lowercase again, which is the first frame.
  if (frames.length > 1) frames.pop();
  return frames;
}

interface SpinnerSignature {
  Args: {
    /** A cli-spinners name. Defaults to "dots". */
    name?: SpinnerName;
    /** Custom frames; overrides `name`. */
    frames?: string[];
    /** Milliseconds per frame. Defaults to the named spinner's interval. */
    interval?: number;
    /** Foreground color. Defaults to "white". */
    color?: string;
  };
}

export default class Spinner extends Component<SpinnerSignature> {
  @tracked frameIndex = 0;

  constructor(owner: Owner, args: SpinnerSignature['Args']) {
    super(owner, args);
    // Runs on the renderer's animation clock, inside an Ember run loop, so the
    // tracked change gets drawn. Unsubscribes when this component is destroyed.
    // The interval is read once, at creation.
    onAnimationTick(this, 1000 / this.interval, () => {
      this.frameIndex = (this.frameIndex + 1) % this.frames.length;
    });
  }

  get spinner() {
    return spinners[this.args.name ?? 'dots'];
  }

  get frames(): string[] {
    return this.args.frames?.length ? this.args.frames : this.spinner.frames;
  }

  get interval(): number {
    return this.args.interval ?? this.spinner.interval;
  }

  get frame(): string {
    return this.frames[this.frameIndex % this.frames.length] ?? '';
  }

  <template>
    <Text
      @fg={{if @color @color "white"}}
      @whiteSpace="pre"
    >{{this.frame}}</Text>
  </template>
}
