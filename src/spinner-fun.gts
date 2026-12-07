import Component from '@glimmer/component';
import spinners, { type SpinnerName } from 'cli-spinners';
import { Box, ScrollBox, Text } from 'opentui-ember';
import Spinner from './spinner.gts';
import DebugOverlay from './debug-overlay.gts';

export default class App extends Component {
  names = Object.keys(spinners) as SpinnerName[];

  <template>
    <DebugOverlay />
    <Box @style={{hash flexDirection="column" width="100%" height="100%"}}>
      <Text @style={{hash flexShrink=0}}>
        Spinners ({{this.names.length}}) · scroll with the arrow keys or mouse
        wheel
      </Text>
      <ScrollBox @focused={{true}} @style={{hash flexGrow=1}}>
        <Box @style={{hash flexDirection="row" flexWrap="wrap" width="100%"}}>
          {{#each this.names as |name|}}
            <Box @style={{hash flexDirection="column" width=40 marginBottom=1}}>
              <Spinner @name={{name}} @color="#00ff00" />
              <Text>{{name}}</Text>
            </Box>
          {{/each}}
        </Box>
      </ScrollBox>
    </Box>
  </template>
}
