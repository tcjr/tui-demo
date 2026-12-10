import assert from 'node:assert/strict';
import test from 'node:test';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { BoxRenderable, type Renderable } from '@opentui/core';
import { MouseButtons } from '@opentui/core/testing';
import { Box, Text, on } from 'opentui-ember';
import { testRender } from 'opentui-ember/test-utils';
import SplitPane, {
  EmberSplitPaneRenderable,
  GutterRenderable,
  Pane,
  paneMovement,
  paneNavigator,
  type PaneMovement,
  type PaneNavigator,
  type SplitDirection,
} from '../../src/components/split-pane.gts';

test('renders panes with generated gutters, drags to resize, and emits sizes-change', async () => {
  const emittedSizes: number[][] = [];
  const callbackSizes: number[][] = [];
  let splitRef: EmberSplitPaneRenderable | undefined;

  class State {
    @tracked direction: SplitDirection = 'horizontal';
    @tracked gutterVisible = true;
    @tracked gutterSize = 1;
    @tracked label = 'initial';
  }
  const state = new State();

  class Harness extends Component {
    state = state;

    captureRef = (el: EmberSplitPaneRenderable) => {
      splitRef = el;
    };

    handleEventSizes = (sizes: number[]) => {
      emittedSizes.push(sizes);
    };

    handlePropSizes = (sizes: number[]) => {
      callbackSizes.push(sizes);
    };

    <template>
      <SplitPane
        @id="outer"
        @width={{60}}
        @height={{20}}
        @direction={{this.state.direction}}
        @gutterSize={{this.state.gutterSize}}
        @gutterVisible={{this.state.gutterVisible}}
        @onSizesChange={{this.handlePropSizes}}
        @ref={{this.captureRef}}
        {{on "sizes-change" this.handleEventSizes}}
        as |split|
      >
        <split.Pane @id="left" @size={{20}} @minSize={{10}}>
          <Text>{{this.state.label}}</Text>
        </split.Pane>
        <split.Pane @id="right" @minSize={{10}}>
          <Text>right</Text>
        </split.Pane>
      </SplitPane>
    </template>
  }

  const setup = await testRender(Harness, { width: 80, height: 24 });
  try {
    await setup.settled();
    await setup.renderOnce();

    assert.ok(splitRef instanceof EmberSplitPaneRenderable);
    assert.deepEqual(
      splitRef.getChildren().map((c) => c.id),
      ['left', 'outer-gutter-0', 'right'],
    );

    const [left, gutter, right] = splitRef.getChildren();
    assert.equal(left!.width, 20);
    assert.equal(gutter!.width, 1);
    assert.equal(right!.width, 39);

    // Drag the gutter at x=20 rightward to x=28.
    await setup.mockMouse.drag(20, 5, 28, 5, MouseButtons.LEFT);
    await setup.settled();
    await setup.renderOnce();

    assert.equal(left!.width, 28);
    assert.equal(right!.width, 31);
    assert.deepEqual(emittedSizes.at(-1), [28, 31]);
    assert.deepEqual(callbackSizes.at(-1), [28, 31]);

    // Unrelated tracked update must not clobber the dragged pane sizes.
    state.label = 'updated';
    await setup.settled();
    await setup.renderOnce();
    assert.equal(left!.width, 28);
    assert.equal(right!.width, 31);

    // Declarative gutter visibility & direction updates reuse and reconfigure gutters.
    state.gutterVisible = false;
    state.gutterSize = 2;
    state.direction = 'vertical';
    await setup.settled();
    await setup.renderOnce();

    const [, updatedGutter] = splitRef.getChildren();
    assert.ok(updatedGutter instanceof GutterRenderable);
    assert.equal(updatedGutter.gutterVisibility, false);
    assert.equal(updatedGutter.height, 2);
    assert.equal(left!.width, 60);
    assert.equal(right!.width, 60);
  } finally {
    await setup.dispose();
  }
});

test('array @sizes with plain <Box> children preserves dragged sizes across re-renders', async () => {
  let splitRef: EmberSplitPaneRenderable | undefined;

  class State {
    @tracked tick = 0;
    @tracked sizes: number[] = [18, 41];
  }
  const state = new State();

  class Harness extends Component {
    state = state;

    // Intentionally returns a fresh array reference every render.
    get currentSizes(): number[] {
      void this.state.tick;
      return [...this.state.sizes];
    }

    captureRef = (el: EmberSplitPaneRenderable) => {
      splitRef = el;
    };

    <template>
      <SplitPane
        @id="arr-split"
        @width={{60}}
        @height={{16}}
        @sizes={{this.currentSizes}}
        @minSizes={{this.state.sizes}}
        @ref={{this.captureRef}}
      >
        <Box @id="a"><Text>A {{this.state.tick}}</Text></Box>
        <Box @id="b"><Text>B</Text></Box>
      </SplitPane>
    </template>
  }

  const setup = await testRender(Harness, { width: 80, height: 24 });
  try {
    await setup.settled();
    await setup.renderOnce();

    assert.ok(splitRef);
    const [a, , b] = splitRef.getChildren();
    assert.equal(a!.width, 18);
    assert.equal(b!.width, 41);

    // Manually resize with minSizes relaxed first so we can verify re-render preservation.
    splitRef.minSizes = [8, 8];
    assert.equal(splitRef.resizeGutter(0, 6), true);
    await setup.renderOnce();
    assert.equal(a!.width, 24);
    assert.equal(b!.width, 35);

    // Re-render with a fresh identical array reference -> keeps dragged size 24/35.
    state.tick = 1;
    await setup.settled();
    await setup.renderOnce();
    assert.equal(a!.width, 24);
    assert.equal(b!.width, 35);

    // Changing @sizes to new values DOES apply.
    state.sizes = [30, 29];
    await setup.settled();
    await setup.renderOnce();
    assert.equal(a!.width, 30);
    assert.equal(b!.width, 29);
  } finally {
    await setup.dispose();
  }
});

test('supports nested splits, conditional panes, resizePane, and captureLayout', async () => {
  let outerRef: EmberSplitPaneRenderable | undefined;
  let innerRef: EmberSplitPaneRenderable | undefined;
  let topRef: BoxRenderable | undefined;

  class State {
    @tracked showBottom = true;
  }
  const state = new State();

  class Harness extends Component {
    state = state;

    setOuter = (el: EmberSplitPaneRenderable) => {
      outerRef = el;
    };
    setInner = (el: EmberSplitPaneRenderable) => {
      innerRef = el;
    };
    setTop = (el: BoxRenderable) => {
      topRef = el;
    };

    <template>
      <SplitPane
        @id="outer"
        @direction="horizontal"
        @width={{60}}
        @height={{20}}
        @ref={{this.setOuter}}
        as |outer|
      >
        <outer.Pane @id="sidebar" @size={{20}} @minSize={{10}}>
          <Text>Sidebar</Text>
        </outer.Pane>
        <outer.Split
          @id="right-stack"
          @direction="vertical"
          @minSize={{20}}
          @ref={{this.setInner}}
          as |inner|
        >
          <inner.Pane
            @id="top"
            @size={{10}}
            @minSize={{5}}
            @ref={{this.setTop}}
          >
            <Text>Top</Text>
          </inner.Pane>
          {{#if this.state.showBottom}}
            <inner.Pane @id="bottom" @minSize={{5}}>
              <Text>Bottom</Text>
            </inner.Pane>
          {{/if}}
        </outer.Split>
      </SplitPane>
    </template>
  }

  const setup = await testRender(Harness, { width: 80, height: 24 });
  try {
    await setup.settled();
    await setup.renderOnce();

    assert.ok(outerRef);
    assert.ok(innerRef);
    assert.ok(topRef);

    assert.deepEqual(
      innerRef.paneList.map((p) => p.id),
      ['top', 'bottom'],
    );
    assert.equal(topRef.height, 10);

    // resizePane grows top pane while respecting bottom's minSize (5).
    assert.equal(innerRef.resizePane(topRef, 3), true);
    await setup.renderOnce();
    assert.equal(topRef.height, 13);

    // Clamps at total - minSize (19 - 5 = 14).
    assert.equal(innerRef.resizePane(topRef, 50), true);
    await setup.renderOnce();
    assert.equal(topRef.height, 14);
    assert.equal(innerRef.resizePane(topRef, 5), false);

    // captureLayout reflects the nested structure.
    const layout = outerRef.paneList.length === 2 ? outerRef : undefined;
    assert.ok(layout);
    const snapshot = await import('../../src/components/split-pane.gts').then(
      (m) => m.captureLayout(outerRef!),
    );
    assert.ok('children' in snapshot);
    assert.equal(snapshot.direction, 'horizontal');
    assert.equal(snapshot.children.length, 2);
    assert.deepEqual(snapshot.children[0], { paneId: 'sidebar' });
    assert.ok('children' in snapshot.children[1]!);
    assert.equal(snapshot.children[1]!.direction, 'vertical');

    // Removing the conditional bottom pane removes its gutter and expands top to fill height.
    state.showBottom = false;
    await setup.settled();
    await setup.renderOnce();
    assert.deepEqual(
      innerRef.getChildren().map((c) => c.id),
      ['top'],
    );
    assert.equal(topRef.height, 20);

    // Re-adding restores the second pane and gutter.
    state.showBottom = true;
    await setup.settled();
    await setup.renderOnce();
    assert.deepEqual(
      innerRef.getChildren().map((c) => c.id),
      ['top', 'right-stack-gutter-0', 'bottom'],
    );
  } finally {
    await setup.dispose();
  }
});

test('paneNavigator and paneMovement modifiers handle focus cycling and pane reordering', async () => {
  const focusHistory: string[] = [];
  const reorderEvents: [number, number][] = [];
  let nav: PaneNavigator | undefined;
  let movement: PaneMovement | undefined;
  let splitRef: EmberSplitPaneRenderable | undefined;

  class Harness extends Component {
    setSplit = (el: EmberSplitPaneRenderable) => {
      splitRef = el;
    };
    onNavReady = (instance: PaneNavigator) => {
      nav = instance;
    };
    onMoveReady = (instance: PaneMovement) => {
      movement = instance;
    };
    handleFocusChange = (current: Renderable) => {
      focusHistory.push(current.id);
    };
    handleReorder = (_split: unknown, from: number, to: number) => {
      reorderEvents.push([from, to]);
    };

    <template>
      <SplitPane
        @id="nav-split"
        @width={{60}}
        @height={{16}}
        @ref={{this.setSplit}}
        {{paneNavigator
          onFocusChange=this.handleFocusChange
          onReady=this.onNavReady
        }}
        {{paneMovement onReorder=this.handleReorder onReady=this.onMoveReady}}
      >
        <Pane @id="p1" @size={{20}} @focusable={{true}} @border={{true}}>
          <Text>One</Text>
        </Pane>
        <Pane @id="p2" @size={{20}} @focusable={{true}} @border={{true}}>
          <Text>Two</Text>
        </Pane>
        <Pane @id="p3" @focusable={{true}} @border={{true}}>
          <Text>Three</Text>
        </Pane>
      </SplitPane>
    </template>
  }

  const setup = await testRender(Harness, { width: 80, height: 24 });
  try {
    await setup.settled();
    await setup.renderOnce();

    assert.ok(nav);
    assert.ok(movement);
    assert.ok(splitRef);

    // Tab cycles through p1 -> p2 -> p3.
    setup.mockInput.pressTab();
    await setup.settled();
    assert.equal(nav.current?.id, 'p1');

    setup.mockInput.pressTab();
    await setup.settled();
    assert.equal(nav.current?.id, 'p2');
    assert.deepEqual(focusHistory, ['p1', 'p2']);

    // Move focused pane p2 left -> swaps with p1.
    assert.equal(movement.move('left'), true);
    await setup.renderOnce();
    assert.deepEqual(
      splitRef.paneList.map((p) => p.id),
      ['p2', 'p1', 'p3'],
    );
    assert.deepEqual(reorderEvents, [[1, 0]]);
  } finally {
    await setup.dispose();
  }
});
