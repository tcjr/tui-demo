import { Span, Text } from 'opentui-ember';
import FishComponent, { FishSprite } from '../fish-base.gts';
import type { FishSizeTier } from '../types.gts';

/** Large slow-gliding reef koi unlocked when the terminal has plenty of room. */
export default class ReefKoi extends FishComponent {
  static readonly speciesId = 'koi';
  static readonly speciesName = 'Reef Koi';
  static readonly sizeTier: FishSizeTier = 'large';
  static readonly fishWidth = 22;
  static readonly fishHeight = 7;
  static readonly minTankWidth = 74;
  static readonly minSwimHeight = 18;
  static readonly speedRange = [1.4, 2.6] as const;
  static readonly tailSpeed = 2.4;
  static readonly layerBase = 40;

  get rightTopTail(): string {
    return this.isTailAlt ? '(\\' : '|\\';
  }

  get rightMidUpperTail(): string {
    return this.isTailAlt ? ' )\\/' : '| \\/';
  }

  get rightMidLowerTail(): string {
    return this.isTailAlt ? ' )/\\' : '| /\\';
  }

  get rightBotTail(): string {
    return this.isTailAlt ? '(/' : '|/';
  }

  get leftTopTail(): string {
    return this.isTailAlt ? '/)' : '/|';
  }

  get leftMidUpperTail(): string {
    return this.isTailAlt ? '\\/( ' : '\\/ |';
  }

  get leftMidLowerTail(): string {
    return this.isTailAlt ? '/\\( ' : '/\\ |';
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
        <Text @paddingLeft={{10}} @fg={{@palette.accent}} @whiteSpace="pre">___</Text>
        {{! prettier-ignore }}
        <Text @paddingLeft={{6}} @fg={{@palette.body}} @whiteSpace="pre">_.-'   `-._</Text>
        {{! prettier-ignore }}
        <Text @fg={{@palette.body}} @whiteSpace="pre"><Span @fg={{@palette.accent}}>{{this.rightTopTail}}</Span>  .'   <Span @fg={{@palette.accent}}>)))</Span>     `.</Text>
        {{! prettier-ignore }}
        <Text @fg={{@palette.body}} @whiteSpace="pre"><Span @fg={{@palette.accent}}>{{this.rightMidUpperTail}}</Span>    <Span @fg={{@palette.accent}}>)))))</Span>   <Span @fg={{@palette.eye}}>°</Span>  \</Text>
        {{! prettier-ignore }}
        <Text @fg={{@palette.body}} @whiteSpace="pre"><Span @fg={{@palette.accent}}>{{this.rightMidLowerTail}}</Span>    <Span @fg={{@palette.accent}}>)))))</Span>    __/</Text>
        {{! prettier-ignore }}
        <Text @fg={{@palette.body}} @whiteSpace="pre"><Span @fg={{@palette.accent}}>{{this.rightBotTail}}</Span>  `._  <Span @fg={{@palette.accent}}>)))</Span>   .'</Text>
        {{! prettier-ignore }}
        <Text @paddingLeft={{7}} @fg={{@palette.body}} @whiteSpace="pre">`-.__.-'</Text>
      {{else}}
        {{! prettier-ignore }}
        <Text @paddingLeft={{9}} @fg={{@palette.accent}} @whiteSpace="pre">___</Text>
        {{! prettier-ignore }}
        <Text @paddingLeft={{5}} @fg={{@palette.body}} @whiteSpace="pre">_.-'   `-._</Text>
        {{! prettier-ignore }}
        <Text @paddingLeft={{3}} @fg={{@palette.body}} @whiteSpace="pre">.'     <Span @fg={{@palette.accent}}>(((</Span>   `.  <Span @fg={{@palette.accent}}>{{this.leftTopTail}}</Span></Text>
        {{! prettier-ignore }}
        <Text @paddingLeft={{2}} @fg={{@palette.body}} @whiteSpace="pre">/  <Span @fg={{@palette.eye}}>°</Span>   <Span @fg={{@palette.accent}}>(((((</Span>    <Span @fg={{@palette.accent}}>{{this.leftMidUpperTail}}</Span></Text>
        {{! prettier-ignore }}
        <Text @paddingLeft={{2}} @fg={{@palette.body}} @whiteSpace="pre">\__    <Span @fg={{@palette.accent}}>(((((</Span>    <Span @fg={{@palette.accent}}>{{this.leftMidLowerTail}}</Span></Text>
        {{! prettier-ignore }}
        <Text @paddingLeft={{5}} @fg={{@palette.body}} @whiteSpace="pre">`.   <Span @fg={{@palette.accent}}>(((</Span>  _.'  <Span @fg={{@palette.accent}}>{{this.leftBotTail}}</Span></Text>
        {{! prettier-ignore }}
        <Text @paddingLeft={{7}} @fg={{@palette.body}} @whiteSpace="pre">`-.__.-'</Text>
      {{/if}}
    </FishSprite>
  </template>
}
