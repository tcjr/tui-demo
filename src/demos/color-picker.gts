import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { B, Box, Span, Text } from 'opentui-ember';
import ColorPicker from '../components/color-picker.gts';
import DebugOverlay from '../components/debug-overlay.gts';

export default class ColorPickerDemo extends Component {
  @tracked color = '#38bdf8';

  handleChange = (hex: string) => {
    this.color = hex;
  };

  <template>
    <DebugOverlay />
    <Box @style={{hash flexDirection="column" padding=1 gap=1 width="100%"}}>
      <Text>
        <B>Color Picker</B>
        <Span @fg="#94a3b8">
          · ↑↓/jk channel · ←→/hl adjust (Shift for larger steps) · Home/End ·
          click/drag tracks or swatches
        </Span>
      </Text>

      <ColorPicker
        @value={{this.color}}
        @onChange={{this.handleChange}}
        @focused={{true}}
        @label="Color"
        @trackWidth={{32}}
      />

      <Box
        @border={{true}}
        @borderStyle="rounded"
        @borderColor={{this.color}}
        @style={{hash flexDirection="row" paddingX=2 paddingY=1 gap=2}}
      >
        <Box @backgroundColor={{this.color}} @style={{hash width=8 height=3}} />
        <Box @style={{hash flexDirection="column" justifyContent="center"}}>
          <Text @fg={{this.color}}>
            <B>Selected: {{this.color}}</B>
          </Text>
          <Text @fg="#94a3b8">
            Sample text and border rendered with the picked color.
          </Text>
        </Box>
      </Box>
    </Box>
  </template>
}
