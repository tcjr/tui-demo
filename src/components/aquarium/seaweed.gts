import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { AnimationTick, Box, Text } from 'opentui-ember';
import { clamp } from './types.gts';

export interface SeaweedSignature {
  Args: {
    x: number;
    height: number;
    bottomRow: number;
    swimTop: number;
    color: string;
    phase: number;
    swaySpeed: number;
    paused?: boolean;
  };
}

interface SeaweedSegment {
  readonly paddingLeft: number;
  readonly char: string;
}

/** A single swaying kelp strand rising from the seabed. */
export default class Seaweed extends Component<SeaweedSignature> {
  @tracked time = 0;

  get fps(): number | undefined {
    return this.args.paused ? undefined : 6;
  }

  advance = (deltaMs: number) => {
    if (this.args.paused) return;
    this.time += clamp(deltaMs / 1000, 0, 0.25);
  };

  get visibleHeight(): number {
    return Math.max(
      0,
      Math.min(this.args.height, this.args.bottomRow - this.args.swimTop),
    );
  }

  get topRow(): number {
    return Math.max(
      this.args.swimTop,
      this.args.bottomRow - this.visibleHeight,
    );
  }

  get boxLeft(): number {
    return Math.max(0, this.args.x - 1);
  }

  get segments(): SeaweedSegment[] {
    const h = this.visibleHeight;
    const baseOffset = this.args.x - this.boxLeft;
    const list: SeaweedSegment[] = [];

    // Render top-to-bottom so the stalk sits cleanly inside one column Box.
    for (let idx = 0; idx < h; idx++) {
      const k = h - 1 - idx;
      const sway = Math.round(
        Math.sin(this.time * this.args.swaySpeed + this.args.phase + k * 0.55) *
          0.65,
      );
      const paddingLeft = Math.max(0, baseOffset + sway);
      const char =
        (k + Math.floor(this.time * 1.4 + this.args.phase)) % 2 === 0
          ? '('
          : ')';
      list.push({ paddingLeft, char });
    }
    return list;
  }

  <template>
    {{#if this.visibleHeight}}
      <Box
        @position="absolute"
        @left={{this.boxLeft}}
        @top={{this.topRow}}
        @zIndex={{5}}
        @flexDirection="column"
      >
        <AnimationTick @fps={{this.fps}} @onTick={{this.advance}} />
        {{#each this.segments as |seg|}}
          <Text
            @paddingLeft={{seg.paddingLeft}}
            @fg={{@color}}
          >{{seg.char}}</Text>
        {{/each}}
      </Box>
    {{/if}}
  </template>
}
