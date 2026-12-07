import { service } from '@ember/service';
import Component from '@glimmer/component';
import { type KeyEvent } from '@opentui/core';
import { type RendererService } from 'opentui-ember';

export default class DebugOverlay extends Component {
  @service('opentui-renderer') declare opentui: RendererService;

  setupCommonDemoKeys = () => {
    // Register this as a global key handler
    this.opentui.renderer.keyInput.on('keypress', (key: KeyEvent) => {
      const renderer = this.opentui.renderer;
      if (key.name === '`' || key.name === '"') {
        this.opentui.renderer.console.toggle();
      } else if (key.name === '.') {
        this.opentui.renderer.toggleDebugOverlay();
      }
    });
  };

  <template>
    {{! No UI }}
    {{(this.setupCommonDemoKeys)}}
  </template>
}
