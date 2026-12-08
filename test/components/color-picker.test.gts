import assert from 'node:assert/strict';
import test from 'node:test';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { testRender } from 'opentui-ember/test-utils';
import ColorPicker, {
  hexToHsl,
  hslToHex,
} from '../../src/components/color-picker.gts';

test('hexToHsl and hslToHex round-trip primary and neutral colors', () => {
  assert.deepEqual(hexToHsl('#ff0000'), { h: 0, s: 100, l: 50 });
  assert.deepEqual(hexToHsl('#00ff00'), { h: 120, s: 100, l: 50 });
  assert.deepEqual(hexToHsl('#0000ff'), { h: 240, s: 100, l: 50 });
  assert.deepEqual(hexToHsl('#ffffff'), { h: 0, s: 0, l: 100 });
  assert.deepEqual(hexToHsl('#000000'), { h: 0, s: 0, l: 0 });

  assert.equal(hslToHex(0, 100, 50), '#ff0000');
  assert.equal(hslToHex(120, 100, 50), '#00ff00');
  assert.equal(hslToHex(240, 100, 50), '#0000ff');
  assert.equal(hslToHex(0, 0, 100), '#ffffff');
  assert.equal(hslToHex(0, 0, 0), '#000000');
});

class ControlledPickerHarness extends Component {
  @tracked color = '#ff0000';
  @tracked focused = true;

  handleChange = (hex: string) => {
    this.color = hex;
  };

  <template>
    <ColorPicker
      @value={{this.color}}
      @onChange={{this.handleChange}}
      @focused={{this.focused}}
      @label="Primary"
      @trackWidth={{20}}
    />
  </template>
}

test('adjusts H, S, and L channels with keyboard and emits updated hex', async () => {
  const setup = await testRender(ControlledPickerHarness, {
    width: 60,
    height: 10,
  });

  try {
    const pressArrow = async (
      dir: 'up' | 'down' | 'left' | 'right',
      modifiers?: { shift?: boolean },
    ) => {
      setup.mockInput.pressArrow(dir, modifiers);
      await setup.settled();
      await setup.renderOnce();
      return setup.captureCharFrame();
    };

    const pressKey = async (key: string) => {
      setup.mockInput.pressKey(key);
      await setup.settled();
      await setup.renderOnce();
      return setup.captureCharFrame();
    };

    await setup.renderOnce();
    let frame = setup.captureCharFrame();
    assert.match(frame, /Primary/);
    assert.match(frame, /#ff0000/);
    assert.match(frame, /▶H/);

    // Shift+Right shifts Hue by +30° -> #ff8000 (orange)
    frame = await pressArrow('right', { shift: true });
    assert.match(frame, /#ff8000/);
    assert.match(frame, /30°/);

    // Move down to Saturation and decrease by 20%
    frame = await pressArrow('down');
    assert.match(frame, /▶S/);
    frame = await pressArrow('left', { shift: true });
    assert.match(frame, /80%/);

    // Move down to Lightness, jump to 0% black, then jump back up -> hue stays preserved!
    frame = await pressArrow('down');
    assert.match(frame, /▶L/);
    frame = await pressKey('HOME');
    assert.match(frame, /#000000/);
    assert.match(frame, /30°/, 'hue is preserved when sliding through black');

    frame = await pressArrow('right', { shift: true });
    assert.match(frame, /20%/);
    assert.doesNotMatch(frame, /#000000/);
  } finally {
    await setup.dispose();
  }
});

test('ignores keyboard input when unfocused', async () => {
  const changes: string[] = [];
  const onChange = (hex: string) => {
    changes.push(hex);
  };
  const UnfocusedPicker = <template>
    <ColorPicker
      @value="#ff0000"
      @onChange={{onChange}}
      @focused={{false}}
      @trackWidth={{16}}
    />
  </template>;

  const setup = await testRender(UnfocusedPicker, { width: 50, height: 10 });

  try {
    await setup.renderOnce();
    setup.mockInput.pressArrow('right');
    setup.mockInput.pressArrow('down');
    await setup.settled();
    await setup.renderOnce();
    assert.deepEqual(changes, []);
  } finally {
    await setup.dispose();
  }
});

test('clicking a quick swatch selects that color', async () => {
  const swatches = ['#ff0000', '#00ff00', '#0000ff'];
  const changes: string[] = [];
  const onChange = (hex: string) => {
    changes.push(hex);
  };
  const SwatchPicker = <template>
    <ColorPicker
      @value="#ff0000"
      @onChange={{onChange}}
      @swatches={{swatches}}
      @trackWidth={{16}}
    />
  </template>;

  const setup = await testRender(SwatchPicker, { width: 50, height: 10 });

  try {
    await setup.renderOnce();
    const lines = setup.captureCharFrame().split('\n');
    const swatchRow = lines.findIndex(
      (line) => line.includes('▓▓') && line.includes('██'),
    );
    assert.ok(swatchRow >= 0, `expected swatch row in:\n${lines.join('\n')}`);

    // Click the second swatch ("██" right after "▓▓ ")
    const secondSwatchCol = lines[swatchRow]!.indexOf('██');
    await setup.mockMouse.click(secondSwatchCol, swatchRow);
    await setup.settled();
    await setup.renderOnce();

    assert.deepEqual(changes, ['#00ff00']);
  } finally {
    await setup.dispose();
  }
});
