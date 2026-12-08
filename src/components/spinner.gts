import type Owner from '@ember/owner';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import spinners, { type SpinnerName } from 'cli-spinners';
import { Text, onAnimationTick } from 'opentui-ember';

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
    <Text @fg={{if @color @color "white"}}>{{this.frame}}</Text>
  </template>
}
