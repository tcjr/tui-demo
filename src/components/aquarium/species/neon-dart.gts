import { Span, Text } from 'opentui-ember';
import FishComponent, { FishSprite } from '../fish-base.gts';
import type { FishSizeTier } from '../types.gts';

/** Tiny neon dart that alternates calm cruising with quick playful bursts. */
export default class NeonDart extends FishComponent {
  static readonly speciesId = 'neon';
  static readonly speciesName = 'Neon Dart';
  static readonly sizeTier: FishSizeTier = 'tiny';
  static readonly fishWidth = 5;
  static readonly fishHeight = 1;
  static readonly minTankWidth = 10;
  static readonly minSwimHeight = 1;
  static readonly speedRange = [5.5, 8.5] as const;
  static readonly tailSpeed = 6.0;
  static readonly layerBase = 10;

  /** Short periodic speed bursts give neon darts a zippy rhythm. */
  protected override get speedMultiplier(): number {
    const burst = Math.sin(this.elapsed * 2.2 + this.phase);
    return burst > 0.72 ? 1.55 : 0.85;
  }

  get rightTail(): string {
    return this.isTailAlt ? '}' : '>';
  }

  get leftTail(): string {
    return this.isTailAlt ? '{' : '<';
  }

  <template>
    <FishSprite
      @col={{this.col}}
      @row={{this.row}}
      @zIndex={{this.zIndex}}
      @fps={{this.fps}}
      @onTick={{this.handleTick}}
      @onPoke={{this.handlePoke}}
    >
      {{#if this.isFacingRight}}
        {{! prettier-ignore }}
        <Text @fg={{@palette.body}}><Span @fg={{@palette.accent}}>{{this.rightTail}}</Span>=<Span @fg={{@palette.accent}}>*</Span><Span @fg={{@palette.eye}}>°</Span>&gt;</Text>
      {{else}}
        {{! prettier-ignore }}
        <Text @fg={{@palette.body}}>&lt;<Span @fg={{@palette.eye}}>°</Span><Span @fg={{@palette.accent}}>*</Span>=<Span @fg={{@palette.accent}}>{{this.leftTail}}</Span></Text>
      {{/if}}
    </FishSprite>
  </template>
}
