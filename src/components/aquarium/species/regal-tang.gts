import { Span, Text } from 'opentui-ember';
import FishComponent, { FishSprite } from '../fish-base.gts';
import type { FishSizeTier } from '../types.gts';

/** Medium reef fish with striped scales and a fluttering forked tail. */
export default class RegalTang extends FishComponent {
  static readonly speciesId = 'tang';
  static readonly speciesName = 'Regal Tang';
  static readonly sizeTier: FishSizeTier = 'medium';
  static readonly fishWidth = 15;
  static readonly fishHeight = 5;
  static readonly minTankWidth = 50;
  static readonly minSwimHeight = 13;
  static readonly speedRange = [2.4, 4.2] as const;
  static readonly tailSpeed = 3.2;
  static readonly layerBase = 30;

  get rightTopTail(): string {
    return this.isTailAlt ? '(\\' : '|\\';
  }

  get rightMidTail(): string {
    return this.isTailAlt ? ' )' : '| ';
  }

  get rightBotTail(): string {
    return this.isTailAlt ? '(/' : '|/';
  }

  get leftTopTail(): string {
    return this.isTailAlt ? '/)' : '/|';
  }

  get leftMidTail(): string {
    return this.isTailAlt ? '( ' : ' |';
  }

  get leftBotTail(): string {
    return this.isTailAlt ? '\\)' : '\\|';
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
        <Text @paddingLeft={{6}} @fg={{@palette.accent}} @whiteSpace="pre">_.-._</Text>
        {{! prettier-ignore }}
        <Text @paddingLeft={{2}} @fg={{@palette.body}} @whiteSpace="pre"><Span @fg={{@palette.accent}}>{{this.rightTopTail}}</Span> /  <Span @fg={{@palette.accent}}>)))</Span>`.</Text>
        {{! prettier-ignore }}
        <Text @paddingLeft={{2}} @fg={{@palette.body}} @whiteSpace="pre"><Span @fg={{@palette.accent}}>{{this.rightMidTail}}X</Span>   <Span @fg={{@palette.accent}}>)))</Span> <Span @fg={{@palette.eye}}>°</Span>&gt;</Text>
        {{! prettier-ignore }}
        <Text @paddingLeft={{2}} @fg={{@palette.body}} @whiteSpace="pre"><Span @fg={{@palette.accent}}>{{this.rightBotTail}}</Span> \  <Span @fg={{@palette.accent}}>)))</Span>.'</Text>
        {{! prettier-ignore }}
        <Text @paddingLeft={{6}} @fg={{@palette.body}} @whiteSpace="pre">`-<Span @fg={{@palette.accent}}>^</Span>-'</Text>
      {{else}}
        {{! prettier-ignore }}
        <Text @paddingLeft={{4}} @fg={{@palette.accent}} @whiteSpace="pre">_.-._</Text>
        {{! prettier-ignore }}
        <Text @paddingLeft={{2}} @fg={{@palette.body}} @whiteSpace="pre">.'<Span @fg={{@palette.accent}}>(((</Span>  \ <Span @fg={{@palette.accent}}>{{this.leftTopTail}}</Span></Text>
        {{! prettier-ignore }}
        <Text @paddingLeft={{1}} @fg={{@palette.body}} @whiteSpace="pre">&lt;<Span @fg={{@palette.eye}}>°</Span> <Span @fg={{@palette.accent}}>(((</Span>   <Span @fg={{@palette.accent}}>X{{this.leftMidTail}}</Span></Text>
        {{! prettier-ignore }}
        <Text @paddingLeft={{2}} @fg={{@palette.body}} @whiteSpace="pre">`.<Span @fg={{@palette.accent}}>(((</Span>  / <Span @fg={{@palette.accent}}>{{this.leftBotTail}}</Span></Text>
        {{! prettier-ignore }}
        <Text @paddingLeft={{4}} @fg={{@palette.body}} @whiteSpace="pre">`-<Span @fg={{@palette.accent}}>^</Span>-'</Text>
      {{/if}}
    </FishSprite>
  </template>
}
