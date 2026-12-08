import assert from 'node:assert/strict';
import test from 'node:test';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { RGBA } from '@opentui/core';
import { Box, Span, Text, on } from 'opentui-ember';
import { testRender } from 'opentui-ember/test-utils';
import SelectList from '../../src/components/select-list.gts';

interface Fruit {
  name: string;
  color: string;
}

const FRUITS: Fruit[] = [
  { name: 'apple', color: '#ff0000' },
  { name: 'banana', color: '#ffff00' },
  { name: 'cherry', color: '#ff00ff' },
];

const MANY = Array.from({ length: 30 }, (_, i) => ({
  name: `item-${String(i).padStart(2, '0')}`,
  color: '#ffffff',
}));

/** Records what the list emits; tests change its tracked state directly. */
class State {
  @tracked items: Fruit[] = FRUITS;
  @tracked focused = true;
  @tracked selectedIndex: number | undefined = undefined;
  @tracked wrap = false;
  events: [string, number, Fruit][] = [];
}

async function renderList(state: State, height = 10) {
  class Host extends Component {
    state = state;
    onChange = (index: number, item: Fruit) =>
      state.events.push(['change', index, item]);
    onSelect = (index: number, item: Fruit) =>
      state.events.push(['select', index, item]);

    <template>
      <Box @height={{height}} @width={{30}}>
        <SelectList
          @items={{this.state.items}}
          @focused={{this.state.focused}}
          @selectedIndex={{this.state.selectedIndex}}
          @wrapSelection={{this.state.wrap}}
          @selectedBackgroundColor="#0000ff"
          {{on "change" this.onChange}}
          {{on "select" this.onSelect}}
          as |fruit selected|
        >
          {{! prettier-ignore }}
          <Text>
            <Span @fg={{fruit.color}}>●</Span> {{fruit.name}}{{if selected " <"}}
          </Text>
        </SelectList>
      </Box>
    </template>
  }

  const setup = await testRender(Host, { width: 40, height });
  const frame = async () => {
    await setup.settled();
    await setup.renderOnce();
    return setup.captureCharFrame();
  };
  const press = async (...keys: string[]) => {
    for (const key of keys) {
      setup.mockInput.pressKey(key);
      await setup.settled();
    }
    return frame();
  };
  return { setup, frame, press };
}

/** The 0-based screen row whose text contains `text`. */
function rowOf(screen: string, text: string): number {
  return screen.split('\n').findIndex((line) => line.includes(text));
}

test('renders each item with the block, marking the selected one', async () => {
  const state = new State();
  const { setup, frame } = await renderList(state);
  try {
    const screen = await frame();
    assert.match(screen, /● apple </);
    assert.match(screen, /● banana\s*$/m);
    assert.match(screen, /● cherry\s*$/m);

    // The block's own colors survive, and the selected row is highlighted.
    const spans = setup.captureSpans();
    const dot = (row: number) =>
      spans.lines[row]!.spans.find((s) => s.text.includes('●'))!;
    assert.ok(dot(0).fg.equals(RGBA.fromHex('#ff0000')), 'apple dot is red');
    assert.ok(dot(1).fg.equals(RGBA.fromHex('#ffff00')), 'banana is yellow');
    assert.ok(dot(0).bg.equals(RGBA.fromHex('#0000ff')), 'row 0 highlighted');
    assert.ok(!dot(1).bg.equals(RGBA.fromHex('#0000ff')), 'row 1 is not');
  } finally {
    await setup.dispose();
  }
});

test('keys move the selection and emit change and select', async () => {
  const state = new State();
  const { setup, press } = await renderList(state);
  try {
    assert.match(await press('j'), /banana </);
    assert.match(await press('ARROW_DOWN'), /cherry </);
    assert.match(await press('ARROW_DOWN'), /cherry </, 'stops at the end');
    assert.match(await press('k'), /banana </);
    assert.match(await press('RETURN'), /banana </);

    assert.deepEqual(
      state.events.map(([event, index, item]) => [event, index, item.name]),
      [
        ['change', 1, 'banana'],
        ['change', 2, 'cherry'],
        ['change', 1, 'banana'],
        ['select', 1, 'banana'],
      ],
    );
  } finally {
    await setup.dispose();
  }
});

test('ignores keys while unfocused', async () => {
  const state = new State();
  state.focused = false;
  const { setup, press } = await renderList(state);
  try {
    assert.match(await press('j', 'j', 'RETURN'), /apple </);
    assert.deepEqual(state.events, []);
  } finally {
    await setup.dispose();
  }
});

test('wrapSelection wraps past either end', async () => {
  const state = new State();
  state.wrap = true;
  const { setup, press } = await renderList(state);
  try {
    assert.match(await press('k'), /cherry </);
    assert.match(await press('j'), /apple </);
  } finally {
    await setup.dispose();
  }
});

test('@selectedIndex wins when it changes', async () => {
  const state = new State();
  state.selectedIndex = 2;
  const { setup, frame, press } = await renderList(state);
  try {
    assert.match(await frame(), /cherry </);
    // A key move without the parent echoing it back stays local...
    assert.match(await press('k'), /banana </);
    // ...until the parent picks a new index.
    state.selectedIndex = 0;
    assert.match(await frame(), /apple </);
  } finally {
    await setup.dispose();
  }
});

test('clicking a row selects it', async () => {
  const state = new State();
  const { setup, frame } = await renderList(state);
  try {
    const row = rowOf(await frame(), 'cherry');
    await setup.mockMouse.click(5, row);
    assert.match(await frame(), /cherry </);
    assert.deepEqual(state.events.at(-1)?.slice(0, 2), ['change', 2]);
  } finally {
    await setup.dispose();
  }
});

test('keeps the selected row in view', async () => {
  const state = new State();
  state.items = MANY;
  const { setup, frame, press } = await renderList(state, 5);
  try {
    assert.match(await frame(), /item-00 </);
    assert.doesNotMatch(await frame(), /item-29/);

    let screen = await press('END');
    assert.match(screen, /item-29 </, 'end scrolls to the last item');
    assert.doesNotMatch(screen, /item-00/);

    screen = await press('HOME');
    assert.match(screen, /item-00 </);

    // Moving the selection from outside scrolls too.
    state.selectedIndex = 15;
    screen = await frame();
    assert.match(screen, /item-15 </);

    // shift+down moves five rows at a time.
    setup.mockInput.pressArrow('down', { shift: true });
    assert.match(await frame(), /item-20 </);
  } finally {
    await setup.dispose();
  }
});
