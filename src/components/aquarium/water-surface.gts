import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { AnimationTick, Box, Span, Text } from 'opentui-ember';

const SURFACE_CHARS = ['~', '≈', '∼', '~', ' ', '~', '∼', '≈'] as const;

export interface WaterSurfaceSignature {
  Args: {
    width: number;
    paused?: boolean;
  };
}

interface WaveSegment {
  readonly text: string;
  readonly light: boolean;
}

/** Animated shimmering wave line along the top row of the aquarium. */
export default class WaterSurface extends Component<WaterSurfaceSignature> {
  @tracked shift = 0;

  get fps(): number | undefined {
    return this.args.paused ? undefined : 3;
  }

  advance = () => {
    if (this.args.paused) return;
    this.shift = (this.shift + 1) % SURFACE_CHARS.length;
  };

  get segments(): WaveSegment[] {
    const width = Math.max(0, Math.floor(this.args.width));
    const segments: WaveSegment[] = [];

    for (let col = 0; col < width; col++) {
      const ch = SURFACE_CHARS[(col + this.shift) % SURFACE_CHARS.length]!;
      const light = (col + this.shift) % 3 === 0;
      const prev = segments[segments.length - 1];
      if (prev && prev.light === light) {
        segments[segments.length - 1] = { text: prev.text + ch, light };
      } else {
        segments.push({ text: ch, light });
      }
    }

    return segments;
  }

  <template>
    <Box
      @position="absolute"
      @top={{0}}
      @left={{0}}
      @zIndex={{2}}
      @style={{hash height=1 width="100%"}}
    >
      <AnimationTick @fps={{this.fps}} @onTick={{this.advance}} />
      <Text @whiteSpace="pre">
        {{~#each this.segments as |seg|~}}
          <Span @fg={{if seg.light "#7dd3fc" "#38bdf8"}}>{{seg.text}}</Span>
        {{~/each~}}
      </Text>
    </Box>
  </template>
}
