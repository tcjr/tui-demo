import Component from '@glimmer/component';
import spinners, { type SpinnerName } from 'cli-spinners';
import { Box, ScrollBox, Text } from 'opentui-ember';
import Spinner from './spinner.gts';
import DebugOverlay from './debug-overlay.gts';

export default class App extends Component {
  names = Object.keys(spinners) as SpinnerName[];

  customs = [
    { name: 'wait', frames: ['wait', 'Wait', 'wAit', 'waIt', 'waiT'] },
    {
      name: 'split',
      frames: [
        'Loading   ',
        'Loadin g  ',
        'Loadin  g ',
        'Loadin   g',
        'Loadi n  g',
        'Loadi  n g',
        'Loadi   ng',
        'Load i  ng',
        'Load  i ng',
        'Load   ing',
        'Loa d  ing',
        'Loa  d ing',
        'Loa   ding',
        'Lo a  ding',
        'Lo  a ding',
        'Lo   ading',
        'L o  ading',
        'L  o ading',
        'L   oading',
        ' L  oading',
        '  L oading',
        '   Loading',
        '   Loading',
        '  L oading',
        ' L  oading',
        'L   oading',
        'L  o ading',
        'L o  ading',
        'Lo   ading',
        'Lo  a ding',
        'Lo a  ding',
        'Loa   ding',
        'Loa  d ing',
        'Loa d  ing',
        'Load   ing',
        'Load  i ng',
        'Load i  ng',
        'Loadi   ng',
        'Loadi  n g',
        'Loadi n  g',
        'Loadin   g',
        'Loadin  g ',
        'Loadin g  ',
        'Loading   ',
      ],
    },
  ];

  get total() {
    return this.names.length + this.customs.length;
  }

  <template>
    <DebugOverlay />
    <Box @style={{hash flexDirection="column" width="100%" height="100%"}}>
      <Text @style={{hash flexShrink=0}}>
        Spinners ({{this.total}}) · scroll with the arrow keys or mouse wheel
      </Text>
      <ScrollBox @focused={{true}} @style={{hash flexGrow=1}}>
        <Box @style={{hash flexDirection="row" flexWrap="wrap" width="100%"}}>
          {{#each this.names as |name|}}
            <Box @style={{hash flexDirection="column" width=40 marginBottom=1}}>
              <Spinner @name={{name}} @color="#00ff00" />
              <Text>{{name}}</Text>
            </Box>
          {{/each}}
          {{#each this.customs as |custom|}}
            <Box @style={{hash flexDirection="column" width=40 marginBottom=1}}>
              <Spinner @frames={{custom.frames}} @color="#00ff00" />
              <Text>custom: {{custom.name}}</Text>
            </Box>
          {{/each}}
        </Box>
      </ScrollBox>
    </Box>
  </template>
}
