import { tracked } from '@glimmer/tracking';
import { Span, Text } from 'opentui-ember';
import FishComponent, { FishSprite } from '../fish-base.gts';
import type { FishSizeTier } from '../types.gts';

/** Small pufferfish that temporarily puffs up spiky when clicked! */
export default class Puffer extends FishComponent {
  static readonly speciesId = 'puffer';
  static readonly speciesName = 'Puffer';
  static readonly sizeTier: FishSizeTier = 'small';
  static readonly fishWidth = 9;
  static readonly fishHeight = 3;
  static readonly minTankWidth = 26;
  static readonly minSwimHeight = 7;
  static readonly speedRange = [3.2, 5.2] as const;
  static readonly tailSpeed = 3.8;
  static readonly layerBase = 20;

  @tracked puffed = false;
  private puffRemaining = 0;

  protected override onPoke(): void {
    this.puffed = true;
    this.puffRemaining = 1.6;
    console.warn('Puffer puffed up!');
  }

  protected override get speedMultiplier(): number {
    return this.puffed ? 0.55 : 1;
  }

  protected override stepMovement(dt: number): void {
    if (this.puffRemaining > 0) {
      this.puffRemaining = Math.max(0, this.puffRemaining - dt);
      if (this.puffRemaining === 0) {
        this.puffed = false;
        console.log('Puffer calmed down and deflated');
      }
    }
    super.stepMovement(dt);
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
      {{#if this.puffed}}
        {{#if this.isFacingRight}}
          {{! prettier-ignore }}
          <Text @paddingLeft={{2}} @fg={{@palette.body}} @whiteSpace="pre"><Span @fg={{@palette.accent}}>*</Span>.---.<Span @fg={{@palette.accent}}>*</Span></Text>
          {{! prettier-ignore }}
          <Text @fg={{@palette.body}} @whiteSpace="pre"><Span @fg={{@palette.accent}}>{{this.rightTail}}*</Span>( <Span @fg={{@palette.accent}}>o</Span> <Span @fg={{@palette.eye}}>°</Span>)<Span @fg={{@palette.accent}}>*</Span></Text>
          {{! prettier-ignore }}
          <Text @paddingLeft={{2}} @fg={{@palette.body}} @whiteSpace="pre"><Span @fg={{@palette.accent}}>*</Span>`---'<Span @fg={{@palette.accent}}>*</Span></Text>
        {{else}}
          {{! prettier-ignore }}
          <Text @fg={{@palette.body}} @whiteSpace="pre"><Span @fg={{@palette.accent}}>*</Span>.---.<Span @fg={{@palette.accent}}>*</Span></Text>
          {{! prettier-ignore }}
          <Text @fg={{@palette.body}} @whiteSpace="pre"><Span @fg={{@palette.accent}}>*</Span>(<Span @fg={{@palette.eye}}>°</Span> <Span @fg={{@palette.accent}}>o</Span> )<Span @fg={{@palette.accent}}>*{{this.leftTail}}</Span></Text>
          {{! prettier-ignore }}
          <Text @fg={{@palette.body}} @whiteSpace="pre"><Span @fg={{@palette.accent}}>*</Span>`---'<Span @fg={{@palette.accent}}>*</Span></Text>
        {{/if}}
      {{else if this.isFacingRight}}
        {{! prettier-ignore }}
        <Text @paddingLeft={{3}} @fg={{@palette.body}} @whiteSpace="pre">.---.</Text>
        {{! prettier-ignore }}
        <Text @fg={{@palette.body}} @whiteSpace="pre"><Span @fg={{@palette.accent}}>{{this.rightTail}}=</Span>( <Span @fg={{@palette.accent}}>~</Span>  <Span @fg={{@palette.eye}}>°</Span>&gt;</Text>
        {{! prettier-ignore }}
        <Text @paddingLeft={{3}} @fg={{@palette.body}} @whiteSpace="pre">`---'</Text>
      {{else}}
        {{! prettier-ignore }}
        <Text @paddingLeft={{1}} @fg={{@palette.body}} @whiteSpace="pre">.---.</Text>
        {{! prettier-ignore }}
        <Text @fg={{@palette.body}} @whiteSpace="pre">&lt;<Span @fg={{@palette.eye}}>°</Span>  <Span @fg={{@palette.accent}}>~</Span> )<Span @fg={{@palette.accent}}>={{this.leftTail}}</Span></Text>
        {{! prettier-ignore }}
        <Text @paddingLeft={{1}} @fg={{@palette.body}} @whiteSpace="pre">`---'</Text>
      {{/if}}
    </FishSprite>
  </template>
}
