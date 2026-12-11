import type Owner from '@ember/owner';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import type { TOC } from '@ember/component/template-only';
import type { AnimationTickCallback, MouseEvent } from '@opentui/core';
import { AnimationTick, Box, on } from 'opentui-ember';
import {
  clamp,
  getTankLayout,
  randomRange,
  type FishDirection,
  type FishSignature,
  type FishSizeTier,
  type FishSpeciesMeta,
  type TankLayout,
} from './types.gts';

export interface FishSpriteSignature {
  Args: {
    col: number;
    row: number;
    zIndex: number;
    fps: number | undefined;
    onTick: AnimationTickCallback;
    onPoke: (event: MouseEvent) => void;
  };
  Blocks: {
    default: [];
  };
}

/**
 * Shared absolute-positioned wrapper for every fish species component.
 * Drives the fish's animation clock via `<AnimationTick>` and handles clicks.
 */
export const FishSprite: TOC<FishSpriteSignature> = <template>
  <Box
    @position="absolute"
    @left={{@col}}
    @top={{@row}}
    @zIndex={{@zIndex}}
    @flexDirection="column"
    {{on "mousedown" @onPoke}}
  >
    <AnimationTick @fps={{@fps}} @onTick={{@onTick}} />
    {{yield}}
  </Box>
</template>;

/**
 * Base Glimmer component class for aquarium fish species.
 *
 * Subclasses declare their static species metadata (`speciesId`, `sizeTier`,
 * dimensions, `speedRange`, etc.), render their own `<template>` with `<Text>`
 * and `<Span>`, and can optionally override `stepMovement` or `onPoke` for
 * species-specific behaviors.
 */
export default class FishComponent extends Component<FishSignature> {
  static readonly speciesId: string = 'fish';
  static readonly speciesName: string = 'Fish';
  static readonly sizeTier: FishSizeTier = 'tiny';
  static readonly fishWidth: number = 6;
  static readonly fishHeight: number = 1;
  static readonly minTankWidth: number = 10;
  static readonly minSwimHeight: number = 1;
  static readonly speedRange: readonly [number, number] = [4, 7];
  static readonly tailSpeed: number = 4;
  static readonly layerBase: number = 10;

  @tracked x: number;
  @tracked baseY: number;
  @tracked y: number;
  @tracked direction: FishDirection;
  @tracked tailFrame: 0 | 1 = 0;

  protected elapsed = 0;
  protected tailPhase: number;
  protected speed: number;
  protected bobAmplitude: number;
  protected bobFrequency: number;
  protected phase: number;
  protected tailSpeed: number;

  constructor(owner: Owner, args: FishSignature['Args']) {
    super(owner, args);
    const meta = this.speciesMeta;
    const layout = getTankLayout(args.tankWidth, args.tankHeight);
    const minX = 1;
    const maxX = Math.max(minX, layout.width - meta.fishWidth - 1);
    const minY = layout.swimTop;
    const maxY = Math.max(minY, layout.swimBottom - meta.fishHeight);

    this.x =
      args.initialX !== undefined
        ? clamp(args.initialX, minX, maxX)
        : randomRange(Math.random, minX, maxX);
    this.baseY =
      args.initialY !== undefined
        ? clamp(args.initialY, minY, maxY)
        : randomRange(Math.random, minY, maxY);
    this.y = this.baseY;
    this.direction = args.initialDirection ?? (Math.random() < 0.5 ? 1 : -1);

    this.speed =
      args.speed ??
      randomRange(Math.random, meta.speedRange[0], meta.speedRange[1]);
    const availableBobRoom = Math.max(0, (maxY - minY) / 2);
    this.bobAmplitude = Math.min(
      availableBobRoom,
      randomRange(Math.random, 0.35, 1.05),
    );
    this.bobFrequency = randomRange(Math.random, 0.7, 1.45);
    this.phase = Math.random() * Math.PI * 2;
    this.tailPhase = Math.random() * 2;
    this.tailSpeed = meta.tailSpeed * randomRange(Math.random, 0.85, 1.15);
  }

  get speciesMeta(): FishSpeciesMeta {
    return this.constructor as unknown as FishSpeciesMeta;
  }

  get layout(): TankLayout {
    return getTankLayout(this.args.tankWidth, this.args.tankHeight);
  }

  get fps(): number | undefined {
    return this.args.paused ? undefined : (this.args.fps ?? 15);
  }

  get col(): number {
    const minX = 1;
    const maxX = Math.max(
      minX,
      this.layout.width - this.speciesMeta.fishWidth - 1,
    );
    return Math.round(clamp(this.x, minX, maxX));
  }

  get row(): number {
    const minY = this.layout.swimTop;
    const maxY = Math.max(
      minY,
      this.layout.swimBottom - this.speciesMeta.fishHeight,
    );
    return Math.round(clamp(this.y, minY, maxY));
  }

  get isFacingRight(): boolean {
    return this.direction === 1;
  }

  get isTailAlt(): boolean {
    return this.tailFrame === 1;
  }

  get zIndex(): number {
    return Math.round(
      this.speciesMeta.layerBase + (this.args.layerOffset ?? 0),
    );
  }

  /** Subclasses can override to vary swimming speed dynamically (e.g. bursts). */
  protected get speedMultiplier(): number {
    return 1;
  }

  /** Subclasses can override to react when the user clicks this fish. */
  protected onPoke(): void {}

  protected stepMovement(dt: number): void {
    const meta = this.speciesMeta;
    const layout = this.layout;
    const minX = 1;
    const maxX = Math.max(minX, layout.width - meta.fishWidth - 1);

    if (maxX > minX) {
      let nextX =
        this.x + this.direction * this.speed * this.speedMultiplier * dt;
      if (nextX >= maxX) {
        nextX = maxX;
        this.direction = -1;
      } else if (nextX <= minX) {
        nextX = minX;
        this.direction = 1;
      }
      this.x = nextX;
    } else {
      this.x = minX;
    }

    const minY = layout.swimTop;
    const maxY = Math.max(minY, layout.swimBottom - meta.fishHeight);
    this.baseY = clamp(this.baseY, minY, maxY);
    const bobOffset =
      Math.sin(this.elapsed * this.bobFrequency + this.phase) *
      this.bobAmplitude;
    this.y = clamp(this.baseY + bobOffset, minY, maxY);
  }

  handleTick: AnimationTickCallback = (deltaMs: number) => {
    if (this.args.paused) return;
    const dt = clamp(deltaMs / 1000, 0, 0.25);
    if (dt <= 0) return;

    this.elapsed += dt;
    this.stepMovement(dt);

    this.tailPhase = (this.tailPhase + dt * this.tailSpeed) % 2;
    const nextFrame: 0 | 1 = Math.floor(this.tailPhase) % 2 === 1 ? 1 : 0;
    if (nextFrame !== this.tailFrame) {
      this.tailFrame = nextFrame;
    }

    if (this.args.onBubble && Math.random() < dt * 0.16) {
      const mouthX =
        this.direction === 1
          ? this.col + this.speciesMeta.fishWidth
          : Math.max(1, this.col - 1);
      const mouthY = this.row + Math.floor(this.speciesMeta.fishHeight / 2);
      this.args.onBubble(mouthX, mouthY);
    }
  };

  handlePoke = (event: MouseEvent) => {
    event.stopPropagation();
    this.direction = this.direction === 1 ? -1 : 1;
    console.log(
      `Poked ${this.speciesMeta.speciesName} (${this.args.palette.name}), turning ${this.direction === 1 ? 'right' : 'left'}`,
    );
    this.onPoke();
    if (this.args.onBubble) {
      const mouthX =
        this.direction === 1
          ? this.col + this.speciesMeta.fishWidth
          : Math.max(1, this.col - 1);
      this.args.onBubble(mouthX, this.row);
    }
  };
}
