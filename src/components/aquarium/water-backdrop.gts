import Component from '@glimmer/component';
import { Box } from 'opentui-ember';

export interface WaterBackdropSignature {
  Args: {
    height: number;
    sandHeight: number;
  };
}

function toHexByte(n: number): string {
  return Math.max(0, Math.min(255, Math.round(n)))
    .toString(16)
    .padStart(2, '0');
}

function rgbHex(r: number, g: number, b: number): string {
  return `#${toHexByte(r)}${toHexByte(g)}${toHexByte(b)}`;
}

/**
 * Renders the vertical ocean-blue water gradient (and sand floor backdrop)
 * as stacked full-width `<Box>` bands.
 */
export default class WaterBackdrop extends Component<WaterBackdropSignature> {
  get rows(): string[] {
    const height = Math.max(0, Math.floor(this.args.height));
    const sandStart = Math.max(0, height - this.args.sandHeight);
    const denom = Math.max(1, height - 1);
    const result: string[] = [];

    for (let row = 0; row < height; row++) {
      if (row >= sandStart) {
        result.push(row === sandStart ? '#2d2216' : '#211910');
      } else {
        const t = row / denom;
        const r = 12 + (5 - 12) * t;
        const g = 74 + (20 - 74) * t;
        const b = 112 + (42 - 112) * t;
        result.push(rgbHex(r, g, b));
      }
    }

    return result;
  }

  <template>
    <Box
      @position="absolute"
      @top={{0}}
      @left={{0}}
      @zIndex={{0}}
      @style={{hash flexDirection="column" width="100%" height="100%"}}
    >
      {{#each this.rows as |color|}}
        <Box
          @backgroundColor={{color}}
          @style={{hash height=1 width="100%" flexShrink=0}}
        />
      {{/each}}
    </Box>
  </template>
}
