import { Span, Text } from 'opentui-ember';
import FishComponent, { FishSprite } from '../fish-base.gts';
import type { FishSizeTier } from '../types.gts';

/** Small striped clownfish with playful vertical bobbing. */
export default class Clownfish extends FishComponent {
  static readonly speciesId = 'clownfish';
  static readonly speciesName = 'Clownfish';
  static readonly sizeTier: FishSizeTier = 'small';
  static readonly fishWidth = 9;
  static readonly fishHeight = 3;
  static readonly minTankWidth = 26;
  static readonly minSwimHeight = 7;
  static readonly speedRange = [3.8, 6.2] as const;
  static readonly tailSpeed = 4.2;
  static readonly layerBase = 20;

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
        <Text @paddingLeft={{3}} @fg={{@palette.body}} @whiteSpace="pre"><Span @fg={{@palette.accent}}>_</Span>.--.</Text>
        {{! prettier-ignore }}
        <Text @fg={{@palette.body}} @whiteSpace="pre"><Span @fg={{@palette.accent}}>{{this.rightTail}}=</Span>(  <Span @fg={{@palette.accent}}>))</Span><Span @fg={{@palette.eye}}>°</Span>&gt;</Text>
        {{! prettier-ignore }}
        <Text @paddingLeft={{3}} @fg={{@palette.body}} @whiteSpace="pre">`-<Span @fg={{@palette.accent}}>^</Span>-'</Text>
      {{else}}
        {{! prettier-ignore }}
        <Text @paddingLeft={{1}} @fg={{@palette.body}} @whiteSpace="pre">.--.<Span @fg={{@palette.accent}}>_</Span></Text>
        {{! prettier-ignore }}
        <Text @fg={{@palette.body}} @whiteSpace="pre">&lt;<Span @fg={{@palette.eye}}>°</Span><Span @fg={{@palette.accent}}>((</Span>  )<Span @fg={{@palette.accent}}>={{this.leftTail}}</Span></Text>
        {{! prettier-ignore }}
        <Text @paddingLeft={{1}} @fg={{@palette.body}} @whiteSpace="pre">`-<Span @fg={{@palette.accent}}>^</Span>-'</Text>
      {{/if}}
    </FishSprite>
  </template>
}
