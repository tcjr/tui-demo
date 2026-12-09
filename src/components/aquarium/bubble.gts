import type Owner from '@ember/owner';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { AnimationTick, Box, Text } from 'opentui-ember';
import { clamp } from './types.gts';

export interface BubbleSignature {
  Args: {
    id: number;
    x: number;
    startY: number;
    topY: number;
    tankWidth: number;
    speed: number;
    phase: number;
    char: string;
    paused?: boolean;
    onPop: (id: number) => void;
  };
}

/**
 * Self-contained rising bubble component that wobbles upward toward the water
 * surface and notifies `@onPop` to unmount itself once it reaches `@topY`.
 */
export default class Bubble extends Component<BubbleSignature> {
  @tracked y: number;
  @tracked elapsed = 0;

  private popped = false;

  constructor(owner: Owner, args: BubbleSignature['Args']) {
    super(owner, args);
    this.y = args.startY;
  }

  get fps(): number | undefined {
    return this.args.paused ? undefined : 12;
  }

  get col(): number {
    const wobble = Math.round(
      Math.sin(this.elapsed * 2.4 + this.args.phase) * 0.5,
    );
    return clamp(
      Math.round(this.args.x) + wobble,
      1,
      Math.max(1, this.args.tankWidth - 2),
    );
  }

  get row(): number {
    return Math.max(this.args.topY, Math.round(this.y));
  }

  advance = (deltaMs: number) => {
    if (this.args.paused || this.popped) return;
    const dt = clamp(deltaMs / 1000, 0, 0.25);
    this.elapsed += dt;
    this.y -= this.args.speed * dt;
    if (this.y < this.args.topY) {
      this.popped = true;
      this.args.onPop(this.args.id);
    }
  };

  <template>
    <Box
      @position="absolute"
      @left={{this.col}}
      @top={{this.row}}
      @zIndex={{8}}
    >
      <AnimationTick @fps={{this.fps}} @onTick={{this.advance}} />
      <Text @fg="#bae6fd">{{@char}}</Text>
    </Box>
  </template>
}
