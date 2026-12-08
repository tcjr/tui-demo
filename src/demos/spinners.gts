import Component from '@glimmer/component';
import spinners, { type SpinnerName } from 'cli-spinners';
import type Owner from '@ember/owner';
import type { BorderSides } from '@opentui/core';
import { Box, ScrollBox, Text, useKeyboard } from 'opentui-ember';
import Spinner, {
  createCappyFillFrames,
  createCappyFrames,
  createSplitFrames,
} from '../components/spinner.gts';
import DebugOverlay from '../components/debug-overlay.gts';
import { tracked } from '@glimmer/tracking';

/** Press a preset's key (1–7) to change the color of every spinner. */
const COLOR_PRESETS = [
  { key: '1', name: 'red', hex: '#ff0000' },
  { key: '2', name: 'green', hex: '#00ff00' },
  { key: '3', name: 'blue', hex: '#3b82f6' },
  { key: '4', name: 'yellow', hex: '#ffff00' },
  { key: '5', name: 'cyan', hex: '#00ffff' },
  { key: '6', name: 'magenta', hex: '#ff00ff' },
  { key: '7', name: 'white', hex: '#ffffff' },
];

/** Only draw the header's bottom edge, as an underline. */
const HEADER_BORDER: BorderSides[] = ['bottom'];

export default class App extends Component {
  color = tracked(COLOR_PRESETS[1]!.hex);

  presets = COLOR_PRESETS;

  constructor(owner: Owner, args: object) {
    super(owner, args);
    useKeyboard(this, (key) => {
      const preset = COLOR_PRESETS.find((p) => p.key === key.name);
      if (preset) this.color.value = preset.hex;
    });
  }

  isCurrent = (hex: string) => hex === this.color.value;

  names = Object.keys(spinners) as SpinnerName[];

  customs = [
    {
      name: 'cappy',
      frames: createCappyFrames('now loading'),
      interval: 200,
    },
    {
      name: 'cappy fill',
      frames: createCappyFillFrames('now loading'),
      interval: 100,
    },
    { name: 'split', frames: createSplitFrames('Loading     ') },
  ];

  get total() {
    return this.names.length + this.customs.length;
  }

  <template>
    <DebugOverlay />
    <Box @style={{hash flexDirection="column" width="100%" height="100%"}}>
      <Box
        @backgroundColor="#1e293b"
        @border={{HEADER_BORDER}}
        @borderColor="#64748b"
        @style={{hash flexDirection="column" flexShrink=0 paddingX=1}}
      >
        <Text>
          Spinners ({{this.total}}) · scroll with the arrow keys or mouse wheel
        </Text>
        <Box @style={{hash flexDirection="row" gap=2}}>
          <Text>Color:</Text>
          {{#each this.presets as |preset|}}
            {{! prettier-ignore }}
            <Text @fg={{preset.hex}}>
              {{if (this.isCurrent preset.hex) "▶" " "}}{{preset.key}} {{preset.name}}
            </Text>
          {{/each}}
        </Box>
      </Box>
      <ScrollBox @focused={{true}} @style={{hash flexGrow=1}}>
        <Box @style={{hash flexDirection="row" flexWrap="wrap" width="100%"}}>
          {{#each this.names as |name|}}
            <Box
              @border={{true}}
              @style={{hash
                flexDirection="column"
                alignItems="center"
                width=40
              }}
            >
              <Spinner @name={{name}} @color={{this.color.value}} />
              <Text>{{name}}</Text>
            </Box>
          {{/each}}
          {{#each this.customs as |custom|}}
            <Box
              @border={{true}}
              @style={{hash
                flexDirection="column"
                alignItems="center"
                width=40
              }}
            >
              <Spinner
                @frames={{custom.frames}}
                @interval={{custom.interval}}
                @color={{this.color.value}}
              />
              <Text>custom: {{custom.name}}</Text>
            </Box>
          {{/each}}
        </Box>
      </ScrollBox>
    </Box>
  </template>
}
