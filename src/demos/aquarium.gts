import type Owner from '@ember/owner';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import type { KeyEvent } from '@opentui/core';
import {
  B,
  Box,
  Span,
  Text,
  useKeyboard,
  useTerminalDimensions,
} from 'opentui-ember';
import Aquarium, {
  MAX_FISH,
  addFishToState,
  createAquariumState,
  removeFishFromState,
  spawnBubbleBurst,
  type AquariumState,
} from '../components/aquarium.gts';
import DebugOverlay from '../components/debug-overlay.gts';

export default class AquariumDemo extends Component {
  @tracked state: AquariumState;
  @tracked fishCount: number;
  @tracked paused = false;
  @tracked showHud = true;
  @tracked revision = 0;

  constructor(owner: Owner, args: object) {
    super(owner, args);
    const dims = useTerminalDimensions(this);
    const initialWidth = Math.max(20, dims.width);
    const initialHeight = Math.max(8, dims.height - 1);
    this.state = createAquariumState(initialWidth, initialHeight);
    this.fishCount = this.state.fish.length;

    useKeyboard(this, this.handleKey);
  }

  get fishLabel(): string {
    return this.fishCount === 1 ? '1 fish' : `${this.fishCount} fish`;
  }

  addFish = (x?: number, y?: number) => {
    const added = addFishToState(this.state, { x, y });
    if (!added) return;
    this.fishCount = this.state.fish.length;
    this.revision++;
  };

  removeFish = () => {
    const removed = removeFishFromState(this.state);
    if (!removed) return;
    this.fishCount = this.state.fish.length;
    this.revision++;
  };

  clearFish = () => {
    if (this.state.fish.length === 0) return;
    this.state.fish.length = 0;
    this.fishCount = 0;
    this.revision++;
  };

  restock = () => {
    this.state = createAquariumState(this.state.width, this.state.height);
    this.fishCount = this.state.fish.length;
    this.revision++;
  };

  handleTankClick = (x: number, y: number) => {
    if (this.state.fish.length < MAX_FISH) {
      this.addFish(x, y);
    } else {
      spawnBubbleBurst(this.state, 5, x, Math.random, y);
      this.revision++;
    }
  };

  handleKey = (key: KeyEvent) => {
    if (key.ctrl || key.meta) return;

    const name = key.name;
    const seq = key.sequence;

    if (
      name === 'a' ||
      name === '+' ||
      name === '=' ||
      name === 'up' ||
      seq === '+' ||
      seq === '='
    ) {
      this.addFish();
    } else if (
      name === 'd' ||
      name === '-' ||
      name === '_' ||
      name === 'down' ||
      name === 'backspace' ||
      seq === '-' ||
      seq === '_'
    ) {
      this.removeFish();
    } else if (name === 'space') {
      this.paused = !this.paused;
    } else if (name === 'b') {
      spawnBubbleBurst(this.state, 6);
      this.revision++;
    } else if (name === 'r') {
      this.restock();
    } else if (name === 'c') {
      this.clearFish();
    } else if (name === 'h') {
      this.showHud = !this.showHud;
      this.revision++;
    }
  };

  <template>
    <DebugOverlay />
    <Box @style={{hash flexDirection="column" width="100%" height="100%"}}>
      {{#if this.showHud}}
        <Box
          @backgroundColor="#0b1f33"
          @style={{hash
            flexDirection="row"
            justifyContent="space-between"
            height=1
            flexShrink=0
            paddingX=1
          }}
        >
          {{! prettier-ignore }}
          <Text @fg="#e2e8f0"><B>Aquarium</B><Span @fg="#7dd3fc"> · {{this.fishLabel}}</Span>{{#if this.paused}}<Span @fg="#fbbf24"> · paused</Span>{{/if}}</Text>
          {{! prettier-ignore }}
          <Text @fg="#94a3b8"><Span @fg="#38bdf8">a/+</Span> add · <Span @fg="#38bdf8">d/-</Span> rm · <Span @fg="#38bdf8">b</Span> bubbles · <Span @fg="#38bdf8">space</Span> pause · <Span @fg="#38bdf8">r</Span> reset · <Span @fg="#38bdf8">h</Span> hide</Text>
        </Box>
      {{/if}}

      <Aquarium
        @state={{this.state}}
        @paused={{this.paused}}
        @revision={{this.revision}}
        @onTankClick={{this.handleTankClick}}
        @style={{hash flexGrow=1 width="100%"}}
      />
    </Box>
  </template>
}
