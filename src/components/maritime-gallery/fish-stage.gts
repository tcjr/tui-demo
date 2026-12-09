import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import type { BoxRenderable } from '@opentui/core';
import { Box, on, type BoxProps } from 'opentui-ember';
import Seabed from '../aquarium/seabed.gts';
import {
  getTankLayout,
  type FishPalette,
  type FishSpeciesClass,
  type SeabedFeature,
  type TankLayout,
} from '../aquarium/types.gts';
import WaterBackdrop from '../aquarium/water-backdrop.gts';
import WaterSurface from '../aquarium/water-surface.gts';

export interface FishStageSignature {
  Args: {
    Species: FishSpeciesClass;
    palette: FishPalette;
    paused?: boolean;
    style?: BoxProps['style'];
  };
}

const NO_FEATURES: readonly SeabedFeature[] = [];

/**
 * A one-fish showcase tank: water, surface and sand, sized by layout, with the
 * chosen species swimming in it. The fish remounts, centered, when the
 * species changes; a palette change just recolors it.
 */
export default class FishStage extends Component<FishStageSignature> {
  @tracked width = 0;
  @tracked height = 0;

  private box: BoxRenderable | null = null;

  get layout(): TankLayout {
    return getTankLayout(this.width, this.height);
  }

  get hasSurface(): boolean {
    return this.layout.surfaceRow >= 0;
  }

  get isMeasured(): boolean {
    return this.width > 0 && this.height > 0;
  }

  /** A one-item list so `{{#each key=}}` remounts the fish per species. */
  get performers(): { id: string; Species: FishSpeciesClass }[] {
    return [{ id: this.args.Species.speciesId, Species: this.args.Species }];
  }

  get startX(): number {
    return Math.floor((this.layout.width - this.args.Species.fishWidth) / 2);
  }

  get startY(): number {
    const { swimTop, swimHeight } = this.layout;
    return (
      swimTop + Math.floor((swimHeight - this.args.Species.fishHeight) / 2)
    );
  }

  captureBox = (box: BoxRenderable) => {
    this.box = box;
    this.measure();
  };

  measure = () => {
    const box = this.box;
    if (!box || box.isDestroyed) {
      return;
    }
    const width = Math.floor(box.width);
    const height = Math.floor(box.height);
    if (width !== this.width) {
      this.width = width;
    }
    if (height !== this.height) {
      this.height = height;
    }
  };

  <template>
    <Box
      @ref={{this.captureBox}}
      @position="relative"
      @overflow="hidden"
      @style={{@style}}
      {{on "resize" this.measure}}
    >
      {{#if this.isMeasured}}
        <WaterBackdrop
          @height={{this.layout.height}}
          @sandHeight={{this.layout.sandHeight}}
        />
        {{#if this.hasSurface}}
          <WaterSurface @width={{this.layout.width}} @paused={{@paused}} />
        {{/if}}
        <Seabed
          @width={{this.layout.width}}
          @topRow={{this.layout.swimBottom}}
          @sandHeight={{this.layout.sandHeight}}
          @features={{NO_FEATURES}}
        />
        {{#each this.performers key="id" as |performer|}}
          <performer.Species
            @palette={{@palette}}
            @tankWidth={{this.layout.width}}
            @tankHeight={{this.layout.height}}
            @paused={{@paused}}
            @initialX={{this.startX}}
            @initialY={{this.startY}}
            @initialDirection={{1}}
            @layerOffset={{0}}
          />
        {{/each}}
      {{/if}}
    </Box>
  </template>
}
