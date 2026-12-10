import type Owner from '@ember/owner';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import type { ComponentLike } from '@glint/template';
import type { KeyEvent } from '@opentui/core';
import {
  B,
  Box,
  Span,
  Text,
  on,
  useKeyboard,
  useRenderer,
} from 'opentui-ember';
import SelectList from './components/select-list.gts';
import ColorPickerDemo from './demos/color-picker.gts';
import CounterDemo from './demos/counter.gts';
import GradientDemo from './demos/gradients.gts';
import MinesweeperDemo from './demos/minesweeper.gts';
import PomodoroDemo from './demos/pomodoro.gts';
import QrDemo from './demos/qr.gts';
import SpinnerDemo from './demos/spinners.gts';
import SplitPaneDemo from './demos/split-pane.gts';

export interface DemoEntry {
  id: string;
  name: string;
  description: string;
  component: ComponentLike;
}

export const DEMOS: readonly DemoEntry[] = [
  {
    id: 'color-picker',
    name: 'Color Picker',
    description:
      'Interactive HSL color picker component with gradient tracks, swatches, and keyboard + mouse input.',
    component: ColorPickerDemo,
  },
  {
    id: 'counter',
    name: 'Counter',
    description: 'Interactive keyboard counter (w/up, s/down)',
    component: CounterDemo,
  },
  {
    id: 'gradient',
    name: 'Gradient',
    description:
      '2D animated gradients via OpenTUI framebuffer post-processing across ASCII art, borders, text, and spinners.',
    component: GradientDemo,
  },
  {
    id: 'minesweeper',
    name: 'Minesweeper',
    description:
      'Classic minesweeper with keyboard navigation, flood-fill reveal, and flagging.',
    component: MinesweeperDemo,
  },
  {
    id: 'pomodoro',
    name: 'Pomodoro Timer',
    description:
      'Focus/break interval timer with OpenTUI AsciiFont digits, a progress bar, and session counters. Live ticking without layout jitter.',
    component: PomodoroDemo,
  },
  {
    id: 'qr',
    name: 'QR Code',
    description: "Renders a scannable QR code using OpenTUI's QRCodeRenderable",
    component: QrDemo,
  },
  {
    id: 'spinner',
    name: 'Spinners',
    description:
      'Scrollable gallery of cli-spinners & custom animations. Demonstrates building a custom TUI component.',
    component: SpinnerDemo,
  },
  {
    id: 'split-pane',
    name: 'Split Pane',
    description:
      'Nested resizable split panes wrapping opentui-split with mouse drag, keyboard resize, focus cycling, and pane reordering.',
    component: SplitPaneDemo,
  },
];

export default class DemoDashboard extends Component {
  @tracked selectedIndex = 0;
  @tracked activeDemo: DemoEntry | null = null;

  demos = DEMOS;
  renderer = useRenderer(this);

  constructor(owner: Owner, args: object) {
    super(owner, args);
    useKeyboard(this, this.handleKey);
  }

  handleSelectionChange = (index: number) => {
    this.selectedIndex = index;
  };

  handleSelectDemo = (index: number, demo: DemoEntry) => {
    this.selectedIndex = index;
    this.activeDemo = demo;
  };

  handleKey = (key: KeyEvent) => {
    if (this.activeDemo) {
      if (key.ctrl && !key.meta && key.name === 'x') {
        key.stopPropagation();
        this.activeDemo = null;
      }
      return;
    }

    if (key.ctrl || key.meta) return;

    if (key.name === 'q' || key.name === 'escape') {
      this.renderer.destroy();
    }
  };

  <template>
    {{#let this.activeDemo as |demo|}}
      {{#if demo}}
        <Box @flexDirection="column" @width="100%" @height="100%">
          <Box
            @flexDirection="column"
            @flexGrow={{1}}
            @flexShrink={{1}}
            @minHeight={{0}}
          >
            <demo.component />
          </Box>
          <Box
            @backgroundColor="#1e293b"
            @height={{1}}
            @flexShrink={{0}}
            @paddingLeft={{1}}
            @paddingRight={{1}}
            @flexDirection="row"
            @justifyContent="space-between"
          >
            <Text @fg="#e2e8f0"><B>{{demo.name}}</B></Text>
            <Text @fg="#94a3b8">
              <Span @fg="#38bdf8">Ctrl-X</Span>
              back to menu
            </Text>
          </Box>
        </Box>
      {{else}}
        <Box @flexDirection="column" @width="100%" @height="100%">
          <Box
            @border={{true}}
            @borderStyle="rounded"
            @borderColor="#475569"
            @height={{3}}
            @flexShrink={{0}}
            @flexDirection="row"
            @justifyContent="space-between"
            @paddingLeft={{1}}
            @paddingRight={{1}}
          >
            <Text>
              <B>OpenTUI + Ember Demos</B>
              <Span @fg="#64748b">({{this.demos.length}})</Span>
            </Text>
            <Text @fg="#64748b">Select a demo to run</Text>
          </Box>

          <Box
            @title="Demos"
            @border={{true}}
            @borderStyle="rounded"
            @borderColor="#475569"
            @flexGrow={{1}}
          >
            <SelectList
              @items={{this.demos}}
              @selectedIndex={{this.selectedIndex}}
              @focused={{true}}
              @wrapSelection={{true}}
              {{on "change" this.handleSelectionChange}}
              {{on "select" this.handleSelectDemo}}
              as |item selected|
            >
              <Box
                @flexDirection="column"
                @paddingLeft={{1}}
                @paddingRight={{1}}
              >
                <Box @flexDirection="row">
                  <Text
                    @width={{2}}
                    @flexShrink={{0}}
                    @fg={{if selected "#38bdf8" "#64748b"}}
                  >
                    {{if selected "▶" ""}}
                  </Text>
                  <Text @fg={{if selected "#ffffff" "#e2e8f0"}}>
                    <B>{{item.name}}</B>
                  </Text>
                </Box>
                <Text
                  @paddingLeft={{2}}
                  @fg={{if selected "#cbd5e1" "#64748b"}}
                >
                  {{item.description}}
                </Text>
              </Box>
            </SelectList>
          </Box>

          <Text @fg="#64748b" @flexShrink={{0}}>
            <Span @fg="#94a3b8">↑↓/jk</Span>
            move
            <Span @fg="#94a3b8">enter</Span>
            open
            <Span @fg="#94a3b8">q/esc</Span>
            quit
          </Text>
        </Box>
      {{/if}}
    {{/let}}
  </template>
}
