import type Owner from '@ember/owner';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import type { KeyEvent } from '@opentui/core';
import {
  AnimationTick,
  B,
  Box,
  Span,
  Text,
  useKeyboard,
  useTerminalDimensions,
} from 'opentui-ember';
import Aquarium, {
  MAX_BUBBLES,
  MAX_FISH,
  createBubbleEntry,
  createFishEntry,
  createSchoolForTank,
  getTankLayout,
  refitFishEntriesForTank,
  type BubbleEntry,
  type FishEntry,
} from '../components/aquarium.gts';
import DebugOverlay from '../components/debug-overlay.gts';

export default class AquariumDemo extends Component {
  @tracked tankWidth: number;
  @tracked tankHeight: number;
  @tracked fish: FishEntry[];
  @tracked bubbles: BubbleEntry[] = [];
  @tracked paused = false;
  @tracked showHud = true;

  private nextFishId = 1;
  private nextBubbleId = 1;

  constructor(owner: Owner, args: object) {
    super(owner, args);
    const dims = useTerminalDimensions(this);
    this.tankWidth = Math.max(20, dims.width);
    this.tankHeight = Math.max(8, dims.height - 1);

    this.fish = createSchoolForTank(this.tankWidth, this.tankHeight, {
      startId: this.nextFishId,
    });
    this.nextFishId += this.fish.length;

    const layout = getTankLayout(this.tankWidth, this.tankHeight);
    const initialBubbleCount = Math.max(
      2,
      Math.min(6, Math.floor(this.tankWidth / 22)),
    );
    const initialBubbles: BubbleEntry[] = [];
    for (let i = 0; i < initialBubbleCount; i++) {
      initialBubbles.push(
        createBubbleEntry(
          this.nextBubbleId++,
          this.tankWidth,
          this.tankHeight,
          {
            y:
              layout.swimTop +
              Math.random() * Math.max(1, layout.swimHeight - 1),
          },
        ),
      );
    }
    this.bubbles = initialBubbles;

    useKeyboard(this, this.handleKey);
  }

  get fishCount(): number {
    return this.fish.length;
  }

  get fishLabel(): string {
    return this.fishCount === 1 ? '1 fish' : `${this.fishCount} fish`;
  }

  get ambientBubbleFps(): number | undefined {
    return this.paused ? undefined : 1;
  }

  addFish = (x?: number, y?: number) => {
    if (this.fish.length >= MAX_FISH) {
      console.warn(`Tank is full (${MAX_FISH} fish max)`);
      return;
    }
    const lastPaletteName = this.fish[this.fish.length - 1]?.palette.name;
    const entry = createFishEntry(
      this.nextFishId++,
      this.tankWidth,
      this.tankHeight,
      { x, y, avoidPaletteName: lastPaletteName },
    );
    this.fish = [...this.fish, entry];
    console.log(
      `Added ${entry.Species.speciesName} (${entry.palette.name}) to tank (${this.fish.length}/${MAX_FISH})`,
    );
    this.spawnBubbleBurst(
      2,
      entry.initialX + Math.floor(entry.Species.fishWidth / 2),
      entry.initialY,
    );
  };

  removeFish = () => {
    if (this.fish.length === 0) {
      console.warn('Cannot remove fish: tank is already empty');
      return;
    }
    const removed = this.fish[this.fish.length - 1]!;
    this.fish = this.fish.slice(0, -1);
    console.log(
      `Removed ${removed.Species.speciesName} (${removed.palette.name}) from tank (${this.fish.length} remaining)`,
    );
  };

  clearFish = () => {
    if (this.fish.length === 0) return;
    const count = this.fish.length;
    this.fish = [];
    console.log(`Cleared all ${count} fish from tank`);
  };

  restock = () => {
    console.log('Restocking tank with a fresh school');
    const fresh = createSchoolForTank(this.tankWidth, this.tankHeight, {
      startId: this.nextFishId,
    });
    this.nextFishId += fresh.length;
    this.fish = fresh;
  };

  spawnBubble = (x?: number, y?: number) => {
    const layout = getTankLayout(this.tankWidth, this.tankHeight);
    if (layout.swimHeight <= 1) return;
    const bubble = createBubbleEntry(
      this.nextBubbleId++,
      this.tankWidth,
      this.tankHeight,
      { x, y },
    );
    const trimmed =
      this.bubbles.length >= MAX_BUBBLES ? this.bubbles.slice(1) : this.bubbles;
    this.bubbles = [...trimmed, bubble];
  };

  spawnBubbleBurst = (count = 5, originX?: number, originY?: number) => {
    const layout = getTankLayout(this.tankWidth, this.tankHeight);
    if (layout.swimHeight <= 1) return;
    const added: BubbleEntry[] = [];
    for (let i = 0; i < count; i++) {
      const x =
        originX !== undefined ? originX + (Math.random() - 0.5) * 4 : undefined;
      const y =
        originY !== undefined ? originY + Math.random() * 1.5 : undefined;
      added.push(
        createBubbleEntry(
          this.nextBubbleId++,
          this.tankWidth,
          this.tankHeight,
          { x, y },
        ),
      );
    }
    const combined = [...this.bubbles, ...added];
    this.bubbles =
      combined.length > MAX_BUBBLES
        ? combined.slice(combined.length - MAX_BUBBLES)
        : combined;
  };

  handleAmbientBubble = () => {
    if (this.paused) return;
    const desired = Math.max(1, Math.min(5, Math.floor(this.tankWidth / 24)));
    if (this.bubbles.length < desired && Math.random() < 0.7) {
      this.spawnBubble();
    }
  };

  handleBubblePop = (id: number) => {
    this.bubbles = this.bubbles.filter((b) => b.id !== id);
  };

  handleTankResize = (width: number, height: number) => {
    if (width === this.tankWidth && height === this.tankHeight) return;
    this.tankWidth = width;
    this.tankHeight = height;
    this.fish = refitFishEntriesForTank(
      this.fish,
      width,
      height,
      () => this.nextFishId++,
    );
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
      console.log(this.paused ? 'Aquarium paused' : 'Aquarium resumed');
    } else if (name === 'b') {
      console.log('Released a burst of 5 bubbles');
      this.spawnBubbleBurst(5);
    } else if (name === 'r') {
      this.restock();
    } else if (name === 'c') {
      this.clearFish();
    } else if (name === 'h') {
      this.showHud = !this.showHud;
    }
  };

  <template>
    <DebugOverlay />
    <AnimationTick
      @fps={{this.ambientBubbleFps}}
      @onTick={{this.handleAmbientBubble}}
    />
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
          <Text @fg="#e2e8f0">
            <B>Aquarium</B>
            <Span @fg="#7dd3fc">· {{this.fishLabel}}</Span>
            {{#if this.paused}}
              <Span @fg="#fbbf24">· paused</Span>
            {{/if}}
          </Text>
          <Text @fg="#94a3b8">
            <Span @fg="#38bdf8">a/+</Span>
            add ·
            <Span @fg="#38bdf8">d/-</Span>
            rm ·
            <Span @fg="#38bdf8">b</Span>
            bubbles ·
            <Span @fg="#38bdf8">space</Span>
            pause ·
            <Span @fg="#38bdf8">r</Span>
            reset ·
            <Span @fg="#38bdf8">h</Span>
            hide
          </Text>
        </Box>
      {{/if}}

      <Aquarium
        @fish={{this.fish}}
        @bubbles={{this.bubbles}}
        @width={{this.tankWidth}}
        @height={{this.tankHeight}}
        @paused={{this.paused}}
        @onTankResize={{this.handleTankResize}}
        @onBubble={{this.spawnBubble}}
        @onBubblePop={{this.handleBubblePop}}
        @style={{hash flexGrow=1 width="100%"}}
      />
    </Box>
  </template>
}
