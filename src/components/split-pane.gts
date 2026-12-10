import { registerDestructor } from '@ember/destroyable';
import {
  capabilities,
  setModifierManager,
  type ModifierManager,
} from '@ember/modifier';
import type Owner from '@ember/owner';
import Component from '@glimmer/component';
import type { ComponentLike, ModifierLike } from '@glint/template';
import {
  Renderable,
  type BoxRenderable,
  type RenderContext,
  type RGBA,
} from '@opentui/core';
import {
  Box,
  OpenTUIElement,
  createRenderableComponent,
  getRenderer,
  useRenderer,
  type BoxProps,
  type BoxSignature,
  type OpenTUIComponentElement,
} from 'opentui-ember';
import {
  GutterRenderable,
  SplitPaneRenderable,
  captureLayout,
  createPaneMovement,
  createPaneNavigator,
  restoreLayout,
  type GutterGlyphs,
  type LayoutNode,
  type PaneDragModifier,
  type PaneMoveDirection,
  type PaneMovement,
  type PaneMovementOptions,
  type PaneNavigator,
  type PaneNavigatorOptions,
  type SplitDirection,
  type SplitPaneGutterOptions,
  type SplitPaneOptions,
} from 'opentui-split';

export {
  GutterRenderable,
  SplitPaneRenderable,
  captureLayout,
  restoreLayout,
  type GutterGlyphs,
  type LayoutNode,
  type PaneDragModifier,
  type PaneMoveDirection,
  type PaneMovement,
  type PaneMovementOptions,
  type PaneNavigator,
  type PaneNavigatorOptions,
  type SplitDirection,
  type SplitPaneGutterOptions,
  type SplitPaneOptions,
};

function sameNumberArray(
  a: readonly number[] | undefined,
  b: readonly number[] | undefined,
): boolean {
  if (a === b) return true;
  if (!a || !b || a.length !== b.length) return false;
  for (let i = 0; i < a.length; i++) {
    if (a[i] !== b[i]) return false;
  }
  return true;
}

/**
 * Ember-ready subclass of `opentui-split`'s `SplitPaneRenderable`.
 *
 * - Bridges `onSizesChange` to an EventEmitter `'sizes-change'` event so
 *   Ember templates can subscribe via `{{on "sizes-change" handler}}`
 *   (since `opentui-ember` routes events through `{{on}}` and blocks `on*` props).
 * - Adds `configurePane()` so child `<Pane>` (and nested `<SplitPane>`)
 *   components can declare their own `@size` and `@minSize` declaratively.
 * - Adds `resizeGutter()` and `resizePane()` for keyboard-driven resizing that
 *   obeys `minSizes` and fires `sizes-change`.
 */
export class EmberSplitPaneRenderable extends SplitPaneRenderable {
  private _userOnSizesChange: ((sizes: number[]) => void) | undefined;

  constructor(ctx: RenderContext, options: SplitPaneOptions) {
    const { onSizesChange, ...rest } = options;
    super(ctx, rest);
    this._userOnSizesChange = onSizesChange;
    super.onSizesChange = (sizes: number[]) => {
      this._userOnSizesChange?.(sizes);
      this.emit('sizes-change', sizes);
    };
  }

  override get id(): string {
    return super.id;
  }

  override set id(value: string) {
    super.id = value;
    // Ember applies @id after initial children mount, so align generated
    // gutter IDs with opentui-split's `${id}-gutter-${index}` convention.
    let gutterIndex = 0;
    for (const child of this.getChildren()) {
      if (child instanceof GutterRenderable) {
        child.id = `${value}-gutter-${gutterIndex++}`;
      }
    }
  }

  override get onSizesChange(): ((sizes: number[]) => void) | undefined {
    return this._userOnSizesChange;
  }

  override set onSizesChange(
    callback: ((sizes: number[]) => void) | null | undefined,
  ) {
    this._userOnSizesChange = callback ?? undefined;
  }

  /**
   * Updates the initial size and/or minimum size for a single child pane
   * without disturbing sibling panes' current sizes.
   */
  configurePane(
    pane: BoxRenderable,
    options: { size?: number; minSize?: number },
  ): void {
    const panes = this.paneList;
    const index = panes.indexOf(pane);
    if (index < 0) return;

    if (options.size !== undefined) {
      const nextSizes = this.sizes;
      if (nextSizes[index] !== options.size) {
        nextSizes[index] = options.size;
        this.sizes = nextSizes;
      }
    }

    if (options.minSize !== undefined) {
      const nextMins = this.minSizes;
      if (nextMins[index] !== options.minSize) {
        nextMins[index] = options.minSize;
        this.minSizes = nextMins;
      }
    }
  }

  /**
   * Moves `gutterIndex` by `delta` terminal cells while respecting `minSizes`
   * of both adjacent panes. Fires `sizes-change` if the sizes changed.
   */
  resizeGutter(gutterIndex: number, delta: number): boolean {
    const panes = this.paneList;
    if (gutterIndex < 0 || gutterIndex >= panes.length - 1 || delta === 0) {
      return false;
    }

    const isHorizontal = this.direction === 'horizontal';
    const current = panes.map((pane, idx) => {
      const layout = pane.getComputedLayout();
      const measured = Math.round(isHorizontal ? layout.width : layout.height);
      return measured > 0 ? measured : (this.sizes[idx] ?? 0);
    });

    const left = gutterIndex;
    const right = gutterIndex + 1;
    const leftSize = current[left] ?? 0;
    const rightSize = current[right] ?? 0;
    const total = leftSize + rightSize;

    const mins = this.minSizes;
    const minL = Math.ceil(mins[left] ?? 0);
    const minR = Math.ceil(mins[right] ?? 0);
    if (total < minL + minR) return false;

    const newLeft = Math.max(minL, Math.min(total - minR, leftSize + delta));
    if (newLeft === leftSize) return false;

    current[left] = newLeft;
    current[right] = total - newLeft;
    this.sizes = current;
    const updated = this.sizes;
    this._userOnSizesChange?.(updated);
    this.emit('sizes-change', updated);
    return true;
  }

  /**
   * Grows (`delta > 0`) or shrinks (`delta < 0`) a specific child pane along
   * this split's axis by adjusting its adjacent gutter.
   */
  resizePane(pane: BoxRenderable, delta: number): boolean {
    const panes = this.paneList;
    const index = panes.indexOf(pane);
    if (index < 0 || panes.length < 2) return false;

    if (index < panes.length - 1) {
      return this.resizeGutter(index, delta);
    }
    return this.resizeGutter(index - 1, -delta);
  }
}

const RawSplitPane = createRenderableComponent(EmberSplitPaneRenderable);

export interface PaneProps {
  /** Initial size in cells along the parent `<SplitPane>` axis. */
  size?: number;
  /** Minimum size in cells while dragging or resizing. */
  minSize?: number;
  id?: BoxProps['id'];
  border?: BoxProps['border'];
  borderStyle?: BoxProps['borderStyle'];
  borderColor?: BoxProps['borderColor'];
  focusedBorderColor?: BoxProps['focusedBorderColor'];
  title?: BoxProps['title'];
  titleAlignment?: BoxProps['titleAlignment'];
  backgroundColor?: BoxProps['backgroundColor'];
  focusable?: BoxProps['focusable'];
  focused?: BoxProps['focused'];
  flexDirection?: BoxProps['flexDirection'];
  justifyContent?: BoxProps['justifyContent'];
  alignItems?: BoxProps['alignItems'];
  alignSelf?: BoxProps['alignSelf'];
  gap?: BoxProps['gap'];
  padding?: BoxProps['padding'];
  paddingX?: BoxProps['paddingX'];
  paddingY?: BoxProps['paddingY'];
  paddingTop?: BoxProps['paddingTop'];
  paddingRight?: BoxProps['paddingRight'];
  paddingBottom?: BoxProps['paddingBottom'];
  paddingLeft?: BoxProps['paddingLeft'];
  visible?: BoxProps['visible'];
  overflow?: BoxProps['overflow'];
  style?: BoxProps['style'];
  ref?: (renderable: BoxRenderable) => void;
}

export interface PaneSignature {
  Element: BoxSignature['Element'];
  Args: PaneProps;
  Blocks: {
    default: [];
  };
}

/**
 * A child pane for `<SplitPane>` that lets each pane declare its own `@size`
 * and `@minSize` alongside standard `<Box>` props and cleans up cleanly even
 * after cross-split pane swaps.
 */
export class Pane extends Component<PaneSignature> {
  private box: BoxRenderable | null = null;
  private lastAppliedSize: number | undefined;
  private lastAppliedMinSize: number | undefined;
  private lastUserRef: ((renderable: BoxRenderable) => void) | undefined;

  constructor(owner: Owner, args: PaneProps) {
    super(owner, args);
    registerDestructor(this, () => {
      // If this pane was swapped into another SplitPane via createPaneMovement,
      // Ember's DOM parent won't match its current OpenTUI parent; detach it
      // cleanly from whichever SplitPane currently holds it.
      const box = this.box;
      if (
        box &&
        !box.isDestroyed &&
        box.parent instanceof SplitPaneRenderable &&
        !box.parent.isDestroyed
      ) {
        box.parent.remove(box);
      }
      this.box = null;
    });
  }

  get syncBox(): (box: BoxRenderable) => void {
    const size = this.args.size;
    const minSize = this.args.minSize;
    const userRef = this.args.ref;

    return (box: BoxRenderable) => {
      const isFirstMount = this.box !== box;
      this.box = box;

      if (box.parent instanceof EmberSplitPaneRenderable) {
        const patch: { size?: number; minSize?: number } = {};
        if (isFirstMount || size !== this.lastAppliedSize) {
          this.lastAppliedSize = size;
          if (size !== undefined) patch.size = size;
        }
        if (isFirstMount || minSize !== this.lastAppliedMinSize) {
          this.lastAppliedMinSize = minSize;
          if (minSize !== undefined) patch.minSize = minSize;
        }
        if (patch.size !== undefined || patch.minSize !== undefined) {
          box.parent.configurePane(box, patch);
        }
      }

      if (isFirstMount || userRef !== this.lastUserRef) {
        this.lastUserRef = userRef;
        userRef?.(box);
      }
    };
  }

  <template>
    <Box
      @id={{@id}}
      @border={{@border}}
      @borderStyle={{@borderStyle}}
      @borderColor={{@borderColor}}
      @focusedBorderColor={{@focusedBorderColor}}
      @title={{@title}}
      @titleAlignment={{@titleAlignment}}
      @backgroundColor={{@backgroundColor}}
      @focusable={{@focusable}}
      @focused={{@focused}}
      @flexDirection={{@flexDirection}}
      @justifyContent={{@justifyContent}}
      @alignItems={{@alignItems}}
      @alignSelf={{@alignSelf}}
      @gap={{@gap}}
      @padding={{@padding}}
      @paddingX={{@paddingX}}
      @paddingY={{@paddingY}}
      @paddingTop={{@paddingTop}}
      @paddingRight={{@paddingRight}}
      @paddingBottom={{@paddingBottom}}
      @paddingLeft={{@paddingLeft}}
      @visible={{@visible}}
      @overflow={{@overflow}}
      @style={{@style}}
      @ref={{this.syncBox}}
      ...attributes
    >
      {{yield}}
    </Box>
  </template>
}

export interface SplitPaneProps {
  /** Layout axis: `"horizontal"` (side-by-side) or `"vertical"` (stacked). Defaults to `"horizontal"`. */
  direction?: SplitDirection;
  /** Initial pane sizes in cells. Value-compared so unrelated re-renders preserve dragged sizes. */
  sizes?: readonly number[];
  /** Minimum pane sizes in cells while dragging. */
  minSizes?: readonly number[];
  /** Gutter width (horizontal) or height (vertical) in cells. Defaults to `1`. */
  gutterSize?: number;
  /** Combined gutter appearance options. Merged with flat `@gutterVisible`/`@gutterColor`/`@gutterGlyphs`. */
  gutterOptions?: SplitPaneGutterOptions;
  /** Show or hide generated gutters. Hidden gutters remain draggable. Defaults to `true`. */
  gutterVisible?: boolean;
  /** Gutter glyph color. */
  gutterColor?: RGBA | string;
  /** Custom direction-specific gutter glyphs. */
  gutterGlyphs?: GutterGlyphs;
  /** Callback invoked when pane sizes change. You can also use `{{on "sizes-change" handler}}`. */
  onSizesChange?: (sizes: number[]) => void;
  /** When nested inside another `<SplitPane>`, initial size along the parent's axis. */
  size?: number;
  /** When nested inside another `<SplitPane>`, minimum size along the parent's axis. */
  minSize?: number;
  id?: BoxProps['id'];
  width?: BoxProps['width'];
  height?: BoxProps['height'];
  minWidth?: BoxProps['minWidth'];
  minHeight?: BoxProps['minHeight'];
  maxWidth?: BoxProps['maxWidth'];
  maxHeight?: BoxProps['maxHeight'];
  flexGrow?: BoxProps['flexGrow'];
  flexShrink?: BoxProps['flexShrink'];
  flexBasis?: BoxProps['flexBasis'];
  border?: BoxProps['border'];
  borderStyle?: BoxProps['borderStyle'];
  borderColor?: BoxProps['borderColor'];
  focusedBorderColor?: BoxProps['focusedBorderColor'];
  title?: BoxProps['title'];
  titleAlignment?: BoxProps['titleAlignment'];
  backgroundColor?: BoxProps['backgroundColor'];
  padding?: BoxProps['padding'];
  paddingX?: BoxProps['paddingX'];
  paddingY?: BoxProps['paddingY'];
  paddingTop?: BoxProps['paddingTop'];
  paddingRight?: BoxProps['paddingRight'];
  paddingBottom?: BoxProps['paddingBottom'];
  paddingLeft?: BoxProps['paddingLeft'];
  margin?: BoxProps['margin'];
  marginX?: BoxProps['marginX'];
  marginY?: BoxProps['marginY'];
  visible?: BoxProps['visible'];
  style?: BoxProps['style'];
  ref?: (renderable: EmberSplitPaneRenderable) => void;
}

export interface SplitPaneContext {
  /** Contextual `<Pane>` component for child panes. */
  readonly Pane: ComponentLike<PaneSignature>;
  /** Contextual `<SplitPane>` component for nested splits. */
  readonly Split: ComponentLike<SplitPaneSignature>;
  /** Current layout direction of this split. */
  readonly direction: SplitDirection;
  /** Moves a gutter by `delta` cells, obeying `minSizes`. */
  readonly resizeGutter: (gutterIndex: number, delta: number) => boolean;
  /** Grows or shrinks a child pane by `delta` cells, obeying `minSizes`. */
  readonly resizePane: (pane: BoxRenderable, delta: number) => boolean;
  /** Resets pane sizes to `sizes` (or back to this component's `@sizes` arg). */
  readonly resetSizes: (sizes?: readonly number[]) => void;
  /** Captures the current split tree as a JSON-serializable `LayoutNode`. */
  readonly captureLayout: () => LayoutNode | null;
}

export interface SplitPaneSignature {
  Element: OpenTUIComponentElement<EmberSplitPaneRenderable>;
  Args: SplitPaneProps;
  Blocks: {
    default: [split: SplitPaneContext];
  };
}

/**
 * Resizable split-pane container wrapping `opentui-split`'s `SplitPaneRenderable`.
 *
 * Supports both parallel `@sizes`/`@minSizes` arrays with `<Box>` children and
 * per-pane `@size`/`@minSize` via the yielded `<split.Pane>` / `<split.Split>`
 * contextual components. Listen for resize updates with `{{on "sizes-change"}}`
 * or `@onSizesChange`.
 */
export class SplitPane extends Component<SplitPaneSignature> {
  private renderable: EmberSplitPaneRenderable | null = null;
  private lastSizesArg: number[] | undefined;
  private lastMinSizesArg: number[] | undefined;
  private lastParentSizeArg: number | undefined;
  private lastParentMinSizeArg: number | undefined;
  private lastUserRef:
    ((renderable: EmberSplitPaneRenderable) => void) | undefined;

  constructor(owner: Owner, args: SplitPaneProps) {
    super(owner, args);
    registerDestructor(this, () => {
      const renderable = this.renderable;
      if (
        renderable &&
        !renderable.isDestroyed &&
        renderable.parent instanceof SplitPaneRenderable &&
        !renderable.parent.isDestroyed
      ) {
        renderable.parent.remove(renderable);
      }
      this.renderable = null;
    });
  }

  get direction(): SplitDirection {
    return this.args.direction ?? 'horizontal';
  }

  get gutterSize(): number {
    return this.args.gutterSize ?? 1;
  }

  get resolvedGutterOptions(): SplitPaneGutterOptions {
    const base = this.args.gutterOptions;
    const visible = this.args.gutterVisible ?? base?.visible ?? true;
    const color = this.args.gutterColor ?? base?.color;
    const glyphs = this.args.gutterGlyphs ?? base?.glyphs;
    return {
      visible,
      ...(color !== undefined ? { color } : {}),
      ...(glyphs !== undefined ? { glyphs } : {}),
    };
  }

  resizeGutter = (gutterIndex: number, delta: number): boolean => {
    return this.renderable?.resizeGutter(gutterIndex, delta) ?? false;
  };

  resizePane = (pane: BoxRenderable, delta: number): boolean => {
    return this.renderable?.resizePane(pane, delta) ?? false;
  };

  resetSizes = (sizes?: readonly number[]): void => {
    const target = sizes ?? this.args.sizes;
    if (!this.renderable || !target) return;
    this.renderable.sizes = [...target];
    this.lastSizesArg = [...target];
  };

  captureCurrentLayout = (): LayoutNode | null => {
    if (!this.renderable || this.renderable.isDestroyed) return null;
    return captureLayout(this.renderable);
  };

  get context(): SplitPaneContext {
    return {
      Pane,
      Split: SplitPane,
      direction: this.direction,
      resizeGutter: this.resizeGutter,
      resizePane: this.resizePane,
      resetSizes: this.resetSizes,
      captureLayout: this.captureCurrentLayout,
    };
  }

  get syncRenderable(): (renderable: EmberSplitPaneRenderable) => void {
    const sizes = this.args.sizes;
    const minSizes = this.args.minSizes;
    const paneSize = this.args.size;
    const paneMinSize = this.args.minSize;
    const onSizesChange = this.args.onSizesChange;
    const userRef = this.args.ref;

    return (renderable: EmberSplitPaneRenderable) => {
      const isFirstMount = this.renderable !== renderable;
      this.renderable = renderable;

      renderable.onSizesChange = onSizesChange;

      if (sizes !== undefined) {
        if (isFirstMount || !sameNumberArray(this.lastSizesArg, sizes)) {
          this.lastSizesArg = [...sizes];
          if (!sameNumberArray(renderable.sizes, sizes)) {
            renderable.sizes = [...sizes];
          }
        }
      } else {
        this.lastSizesArg = undefined;
      }

      if (minSizes !== undefined) {
        if (isFirstMount || !sameNumberArray(this.lastMinSizesArg, minSizes)) {
          this.lastMinSizesArg = [...minSizes];
          if (!sameNumberArray(renderable.minSizes, minSizes)) {
            renderable.minSizes = [...minSizes];
          }
        }
      } else {
        this.lastMinSizesArg = undefined;
      }

      if (renderable.parent instanceof EmberSplitPaneRenderable) {
        const patch: { size?: number; minSize?: number } = {};
        if (isFirstMount || paneSize !== this.lastParentSizeArg) {
          this.lastParentSizeArg = paneSize;
          if (paneSize !== undefined) patch.size = paneSize;
        }
        if (isFirstMount || paneMinSize !== this.lastParentMinSizeArg) {
          this.lastParentMinSizeArg = paneMinSize;
          if (paneMinSize !== undefined) patch.minSize = paneMinSize;
        }
        if (patch.size !== undefined || patch.minSize !== undefined) {
          renderable.parent.configurePane(renderable, patch);
        }
      }

      if (isFirstMount || userRef !== this.lastUserRef) {
        this.lastUserRef = userRef;
        userRef?.(renderable);
      }
    };
  }

  <template>
    <RawSplitPane
      @id={{@id}}
      @direction={{this.direction}}
      @gutterSize={{this.gutterSize}}
      @gutterOptions={{this.resolvedGutterOptions}}
      @width={{@width}}
      @height={{@height}}
      @minWidth={{@minWidth}}
      @minHeight={{@minHeight}}
      @maxWidth={{@maxWidth}}
      @maxHeight={{@maxHeight}}
      @flexGrow={{@flexGrow}}
      @flexShrink={{@flexShrink}}
      @flexBasis={{@flexBasis}}
      @border={{@border}}
      @borderStyle={{@borderStyle}}
      @borderColor={{@borderColor}}
      @focusedBorderColor={{@focusedBorderColor}}
      @title={{@title}}
      @titleAlignment={{@titleAlignment}}
      @backgroundColor={{@backgroundColor}}
      @padding={{@padding}}
      @paddingX={{@paddingX}}
      @paddingY={{@paddingY}}
      @paddingTop={{@paddingTop}}
      @paddingRight={{@paddingRight}}
      @paddingBottom={{@paddingBottom}}
      @paddingLeft={{@paddingLeft}}
      @margin={{@margin}}
      @marginX={{@marginX}}
      @marginY={{@marginY}}
      @visible={{@visible}}
      @style={{@style}}
      @ref={{this.syncRenderable}}
      ...attributes
    >
      {{yield this.context}}
    </RawSplitPane>
  </template>
}

export default SplitPane;

/**
 * Ember lifecycle hook wrapping `opentui-split`'s `createPaneNavigator`.
 * Automatically disposes keyboard bindings when `target` is destroyed.
 */
export function usePaneNavigator(
  target: object,
  options: PaneNavigatorOptions = {},
): PaneNavigator {
  const renderer = useRenderer(target);
  const navigator = createPaneNavigator(renderer, options);
  registerDestructor(target, () => {
    navigator.dispose();
  });
  return navigator;
}

/**
 * Ember lifecycle hook wrapping `opentui-split`'s `createPaneMovement`.
 * Automatically disposes drag-and-drop and keyboard bindings when `target` is destroyed.
 */
export function usePaneMovement(
  target: object,
  options: PaneMovementOptions = {},
): PaneMovement {
  const renderer = useRenderer(target);
  const movement = createPaneMovement(renderer, options);
  registerDestructor(target, () => {
    movement.dispose();
  });
  return movement;
}

export interface PaneNavigatorModifierNamedArgs extends Omit<
  PaneNavigatorOptions,
  'root'
> {
  /** Set to `false` to disable navigation without removing the modifier. Defaults to `true`. */
  enabled?: boolean;
  /** Called with the `PaneNavigator` instance whenever it is created. */
  onReady?: (navigator: PaneNavigator) => void;
}

interface PaneNavigatorModifierState {
  element: OpenTUIElement | null;
  navigator: PaneNavigator | null;
  named: PaneNavigatorModifierNamedArgs;
  enabled: boolean;
  wrap: boolean | undefined;
  keymap: PaneNavigatorOptions['keymap'];
  isPane: PaneNavigatorOptions['isPane'];
}

function createPaneNavigatorManager(
  owner: Owner,
): ModifierManager<PaneNavigatorModifierState> {
  const rebuild = (
    state: PaneNavigatorModifierState,
    named: PaneNavigatorModifierNamedArgs,
  ) => {
    state.navigator?.dispose();
    state.navigator = null;
    state.named = named;
    state.enabled = named.enabled !== false;
    state.wrap = named.wrap;
    state.keymap = named.keymap;
    state.isPane = named.isPane;

    if (!state.enabled || !state.element?.renderable) return;
    const renderer = getRenderer(owner);
    if (!renderer) return;

    const navigator = createPaneNavigator(renderer, {
      root: state.element.renderable,
      wrap: named.wrap,
      keymap: named.keymap,
      isPane: named.isPane,
      onFocusChange: (current, previous) => {
        state.named.onFocusChange?.(current, previous);
      },
    });
    state.navigator = navigator;
    named.onReady?.(navigator);
  };

  return {
    capabilities: capabilities('3.22'),
    createModifier: () => ({
      element: null,
      navigator: null,
      named: {},
      enabled: true,
      wrap: undefined,
      keymap: undefined,
      isPane: undefined,
    }),
    installModifier(state, element, args) {
      if (!(element instanceof OpenTUIElement)) return;
      state.element = element;
      rebuild(state, args.named as PaneNavigatorModifierNamedArgs);
    },
    updateModifier(state, args) {
      const named = args.named as PaneNavigatorModifierNamedArgs;
      state.named = named;
      const nextEnabled = named.enabled !== false;
      if (
        nextEnabled !== state.enabled ||
        named.wrap !== state.wrap ||
        named.keymap !== state.keymap ||
        named.isPane !== state.isPane
      ) {
        rebuild(state, named);
      }
    },
    destroyModifier(state) {
      state.navigator?.dispose();
      state.navigator = null;
      state.element = null;
    },
  };
}

/**
 * Modifier that attaches `createPaneNavigator` scoped to the element's renderable subtree
 * (Tab / Shift+Tab focus cycling) and disposes it automatically on teardown.
 */
export const paneNavigator = setModifierManager(
  (owner) => createPaneNavigatorManager(owner),
  {},
) as unknown as ModifierLike<{
  Element: Element;
  Args: {
    Positional: [];
    Named: PaneNavigatorModifierNamedArgs;
  };
}>;

export interface PaneMovementModifierNamedArgs extends Omit<
  PaneMovementOptions,
  'root'
> {
  /** Set to `false` to disable pane drag-and-drop and keyboard reordering. Defaults to `true`. */
  enabled?: boolean;
  /** Called with the `PaneMovement` instance whenever it is created. */
  onReady?: (movement: PaneMovement) => void;
}

interface PaneMovementModifierState {
  element: OpenTUIElement | null;
  movement: PaneMovement | null;
  named: PaneMovementModifierNamedArgs;
  enabled: boolean;
  modifier: PaneMovementOptions['modifier'];
  handle: PaneMovementOptions['handle'];
  cursor: PaneMovementOptions['cursor'];
  highlight: PaneMovementOptions['highlight'];
  keymap: PaneMovementOptions['keymap'];
  isPane: PaneMovementOptions['isPane'];
}

function createPaneMovementManager(
  owner: Owner,
): ModifierManager<PaneMovementModifierState> {
  const rebuild = (
    state: PaneMovementModifierState,
    named: PaneMovementModifierNamedArgs,
  ) => {
    state.movement?.dispose();
    state.movement = null;
    state.named = named;
    state.enabled = named.enabled !== false;
    state.modifier = named.modifier;
    state.handle = named.handle;
    state.cursor = named.cursor;
    state.highlight = named.highlight;
    state.keymap = named.keymap;
    state.isPane = named.isPane;

    if (
      !state.enabled ||
      !state.element?.renderable ||
      !(state.element.renderable instanceof Renderable)
    ) {
      return;
    }
    const renderer = getRenderer(owner);
    if (!renderer) return;

    const movement = createPaneMovement(renderer, {
      root: state.element.renderable,
      modifier: named.modifier,
      handle: named.handle,
      cursor: named.cursor,
      highlight: named.highlight,
      keymap: named.keymap,
      isPane: named.isPane,
      onReorder: (split, from, to) => {
        state.named.onReorder?.(split, from, to);
      },
      onSwap: (first, second) => {
        state.named.onSwap?.(first, second);
      },
    });
    state.movement = movement;
    named.onReady?.(movement);
  };

  return {
    capabilities: capabilities('3.22'),
    createModifier: () => ({
      element: null,
      movement: null,
      named: {},
      enabled: true,
      modifier: undefined,
      handle: undefined,
      cursor: undefined,
      highlight: undefined,
      keymap: undefined,
      isPane: undefined,
    }),
    installModifier(state, element, args) {
      if (!(element instanceof OpenTUIElement)) return;
      state.element = element;
      rebuild(state, args.named as PaneMovementModifierNamedArgs);
    },
    updateModifier(state, args) {
      const named = args.named as PaneMovementModifierNamedArgs;
      state.named = named;
      const nextEnabled = named.enabled !== false;
      if (
        nextEnabled !== state.enabled ||
        named.modifier !== state.modifier ||
        named.handle !== state.handle ||
        named.cursor !== state.cursor ||
        named.highlight !== state.highlight ||
        named.keymap !== state.keymap ||
        named.isPane !== state.isPane
      ) {
        rebuild(state, named);
      }
    },
    destroyModifier(state) {
      state.movement?.dispose();
      state.movement = null;
      state.element = null;
    },
  };
}

/**
 * Modifier that attaches `createPaneMovement` scoped to the element's renderable subtree
 * (mouse drag-and-drop + Alt+arrow pane reordering/swapping) and disposes it automatically.
 */
export const paneMovement = setModifierManager(
  (owner) => createPaneMovementManager(owner),
  {},
) as unknown as ModifierLike<{
  Element: Element;
  Args: {
    Positional: [];
    Named: PaneMovementModifierNamedArgs;
  };
}>;
