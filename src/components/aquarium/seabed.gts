import Component from '@glimmer/component';
import { Box, Span, Text } from 'opentui-ember';
import type { SeabedFeature } from './types.gts';

export interface SeabedSignature {
  Args: {
    width: number;
    topRow: number;
    sandHeight: number;
    features: readonly SeabedFeature[];
  };
}

interface SandRun {
  readonly text: string;
  readonly color: string;
}

/** Renders the textured sandy seabed with colored pebbles and coral accents. */
export default class Seabed extends Component<SeabedSignature> {
  get sandRows(): SandRun[][] {
    const width = Math.max(0, Math.floor(this.args.width));
    const sandHeight = Math.max(0, Math.floor(this.args.sandHeight));
    if (width === 0 || sandHeight === 0) return [];

    const featureByCol = new Map<number, SeabedFeature>();
    for (const feature of this.args.features) {
      featureByCol.set(feature.x, feature);
    }

    const rows: SandRun[][] = [];
    for (let sRow = 0; sRow < sandHeight; sRow++) {
      const runs: SandRun[] = [];
      for (let col = 0; col < width; col++) {
        let ch: string;
        let color: string;
        const feature = sRow === 0 ? featureByCol.get(col) : undefined;

        if (feature) {
          ch = feature.char;
          color = feature.color;
        } else {
          const pattern = (col * 7 + sRow * 13) % 11;
          if (sRow === 0) {
            ch = pattern < 4 ? '░' : pattern < 8 ? '▒' : '·';
            color = pattern < 5 ? '#b59461' : '#8c7352';
          } else {
            ch = pattern < 5 ? '▒' : '░';
            color = pattern < 6 ? '#6e593e' : '#8c7352';
          }
        }

        const prev = runs[runs.length - 1];
        if (prev && prev.color === color) {
          runs[runs.length - 1] = { text: prev.text + ch, color };
        } else {
          runs.push({ text: ch, color });
        }
      }
      rows.push(runs);
    }
    return rows;
  }

  <template>
    {{#if this.sandRows.length}}
      <Box
        @position="absolute"
        @top={{@topRow}}
        @left={{0}}
        @zIndex={{2}}
        @style={{hash flexDirection="column" width="100%"}}
      >
        {{#each this.sandRows as |runs|}}
          <Text>
            {{~#each runs as |run|~}}
              <Span @fg={{run.color}}>{{run.text}}</Span>
            {{~/each~}}
          </Text>
        {{/each}}
      </Box>
    {{/if}}
  </template>
}
