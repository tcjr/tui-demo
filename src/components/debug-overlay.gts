import { registerDestructor } from '@ember/destroyable';
import type Owner from '@ember/owner';
import Component from '@glimmer/component';
import type { KeyEvent } from '@opentui/core';
import { useKeyboard, useRenderer } from 'opentui-ember';

export default class DebugOverlay extends Component {
  renderer = useRenderer(this);

  constructor(owner: Owner, args: object) {
    super(owner, args);
    useKeyboard(this, (key: KeyEvent) => {
      if (key.name === '`' || key.name === '"') {
        this.renderer.console.toggle();
      } else if (key.name === '.') {
        this.renderer.toggleDebugOverlay();
      }
    });
    registerDestructor(this, () => {
      if (this.renderer.isDestroyed) return;
      this.renderer.console.hide();
      this.renderer.configureDebugOverlay({ enabled: false });
    });
  }

  <template></template>
}
