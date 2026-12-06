import { service } from '@ember/service';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import type { KeyEvent } from '@opentui/core';
import { B, Box, RendererService, Text, onKey } from 'opentui-ember';

export default class App extends Component {
  @service('opentui-renderer') declare opentui: RendererService;
  @tracked count = 0;

  handleKey = (key: KeyEvent) => {
    if (key.name === 'w' || key.name === 'up') {
      this.count++;
    } else if (key.name === 's' || key.name === 'down') {
      this.count--;
    } else if (key.name === 'q' || key.name === 'escape') {
      this.opentui.renderer.destroy();
    }
  };

  <template>
    <Box
      @flexDirection="column"
      @style={{hash border=true padding=1 width=44 height=7}}
      {{onKey this.handleKey}}
    >
      <Text><B>OpenTUI + Ember (Node + pnpm)</B></Text>
      <Text>Count: {{this.count}}</Text>
      <Text>w/up: +1 | s/down: -1 | q/esc: quit</Text>
    </Box>
  </template>
}
