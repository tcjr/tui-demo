import type Owner from '@ember/owner';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import type { BorderSides, KeyEvent } from '@opentui/core';
import {
  AsciiFont,
  B,
  Box,
  I,
  ScrollBox,
  Span,
  Text,
  useKeyboard,
} from 'opentui-ember';
import DebugOverlay from '../components/debug-overlay.gts';
import Gradient, {
  GRADIENT_NAMES,
  type GradientName,
} from '../components/gradient.gts';
import Spinner from '../components/spinner.gts';

const HEADER_BORDER: BorderSides[] = ['bottom'];

const ANGLES = [
  { degrees: 0, label: '0° horizontal' },
  { degrees: 45, label: '45° diagonal' },
  { degrees: 90, label: '90° vertical' },
  { degrees: 135, label: '135° reverse diag' },
] as const;

const SWATCH = '█'.repeat(26);

export default class GradientDemo extends Component {
  @tracked presetIndex = GRADIENT_NAMES.indexOf('vice');
  @tracked angleIndex = 0;
  @tracked animated = true;

  presets = GRADIENT_NAMES;
  swatch = SWATCH;

  constructor(owner: Owner, args: object) {
    super(owner, args);
    useKeyboard(this, this.handleKey);
  }

  get presetName(): GradientName {
    return GRADIENT_NAMES[this.presetIndex] ?? 'vice';
  }

  get angle(): number {
    return ANGLES[this.angleIndex]?.degrees ?? 0;
  }

  get angleLabel(): string {
    return ANGLES[this.angleIndex]?.label ?? '0° horizontal';
  }

  isSelected = (name: GradientName): boolean => name === this.presetName;

  handleKey = (key: KeyEvent) => {
    if (key.ctrl || key.meta) return;

    if (key.name === 'right' || key.name === 'l') {
      this.presetIndex = (this.presetIndex + 1) % GRADIENT_NAMES.length;
    } else if (key.name === 'left' || key.name === 'h') {
      this.presetIndex =
        (this.presetIndex - 1 + GRADIENT_NAMES.length) % GRADIENT_NAMES.length;
    } else if (key.name === 'a') {
      this.angleIndex = (this.angleIndex + 1) % ANGLES.length;
    } else if (key.name === 'space') {
      this.animated = !this.animated;
    }
  };

  <template>
    <DebugOverlay />
    <Box @flexDirection="column" @width="100%" @height="100%">
      <Box
        @backgroundColor="#1e293b"
        @border={{HEADER_BORDER}}
        @borderColor="#64748b"
        @flexDirection="column"
        @flexShrink={{0}}
        @paddingX={{1}}
      >
        <Text>
          <B>Gradients</B>
          <Span @fg="#94a3b8">
            · framebuffer post-processing across any OpenTUI subtree
          </Span>
        </Text>
        <Text @fg="#94a3b8">
          <Span @fg="#38bdf8">←→/hl</Span>
          preset ({{this.presetName}}) ·
          <Span @fg="#38bdf8">a</Span>
          angle ({{this.angleLabel}}) ·
          <Span @fg="#38bdf8">space</Span>
          motion ({{if this.animated "on" "off"}}) ·
          <Span @fg="#38bdf8">↑↓</Span>
          scroll
        </Text>
      </Box>

      <ScrollBox @focused={{true}} @flexGrow={{1}}>
        <Box @flexDirection="column" @padding={{1}} @gap={{1}} @width="100%">
          <Gradient
            @name={{this.presetName}}
            @angle={{this.angle}}
            @animated={{this.animated}}
            @border={{true}}
            @borderStyle="rounded"
            @title="Single <Gradient> Subtree"
            @style={{hash flexDirection="column" paddingX=2 paddingY=1 gap=1}}
          >
            <AsciiFont @text="OPENTUI-Ember" @font="tiny" />
            <Box @flexDirection="row" @gap={{1}}>
              <Spinner @name="dots" />
              <Text>
                <B>One 2D gradient</B>
                spanning
                <I>ASCII art, rounded borders, styled text, and a live spinner</I>
              </Text>
            </Box>
          </Gradient>

          <Text @fg="#94a3b8">
            <B>Built-in Presets ({{this.presets.length}})</B>
          </Text>

          <Box @flexDirection="row" @flexWrap="wrap" @width="100%">
            {{#each this.presets as |preset|}}
              <Gradient
                @name={{preset}}
                @angle={{this.angle}}
                @animated={{this.animated}}
                @border={{true}}
                @borderStyle="rounded"
                @style={{hash
                  flexDirection="column"
                  width=30
                  paddingX=1
                  marginRight=1
                  marginBottom=1
                }}
              >
                <Text @whiteSpace="pre"><B>{{if
                      (this.isSelected preset)
                      "▶ "
                      "  "
                    }}{{preset}}</B></Text>
                <Text>The quick brown fox jumps</Text>
                <Text>{{this.swatch}}</Text>
              </Gradient>
            {{/each}}
          </Box>
        </Box>
      </ScrollBox>
    </Box>
  </template>
}
