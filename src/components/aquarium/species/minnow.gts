import { Span, Text } from 'opentui-ember';
import FishComponent, { FishSprite } from '../fish-base.gts';
import type { FishSizeTier } from '../types.gts';

/** Tiny nimble minnow (`><((°>` / `<°))><`). */
export default class Minnow extends FishComponent {
  static readonly speciesId = 'minnow';
  static readonly speciesName = 'Minnow';
  static readonly sizeTier: FishSizeTier = 'tiny';
  static readonly fishWidth = 6;
  static readonly fishHeight = 1;
  static readonly minTankWidth = 10;
  static readonly minSwimHeight = 1;
  static readonly speedRange = [5.5, 9.0] as const;
  static readonly tailSpeed = 5.5;
  static readonly layerBase = 10;

  get rightTail(): string {
    return this.isTailAlt ? '}-' : '><';
  }

  get leftTail(): string {
    return this.isTailAlt ? '-{' : '><';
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
        <Text @fg={{@palette.body}}><Span @fg={{@palette.accent}}>{{this.rightTail}}</Span>(<Span @fg={{@palette.accent}}>(</Span><Span @fg={{@palette.eye}}>°</Span>&gt;</Text>
      {{else}}
        {{! prettier-ignore }}
        <Text @fg={{@palette.body}}>&lt;<Span @fg={{@palette.eye}}>°</Span><Span @fg={{@palette.accent}}>)</Span>)<Span @fg={{@palette.accent}}>{{this.leftTail}}</Span></Text>
      {{/if}}
    </FishSprite>
  </template>
}
