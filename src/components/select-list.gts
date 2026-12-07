import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import { fn } from '@ember/helper';
import {
  capabilities,
  setModifierManager,
  type ModifierManager,
} from '@ember/modifier';
import type { ModifierLike } from '@glint/template';
import type Owner from '@ember/owner';
import {
  ScrollBoxRenderable,
  type KeyEvent,
  type Renderable,
} from '@opentui/core';
import {
  Box,
  OpenTUIElement,
  ScrollBox,
  on,
  ref,
  useKeyboard,
  type ScrollBoxSignature,
} from 'opentui-ember';

export interface SelectListSignature<T> {
  Args: {
    /** The items to list; each one is passed to the block to render. */
    items: readonly T[];
    /**
     * The selected item. Moving with the keyboard changes the selection
     * locally until this argument changes, which then wins.
     */
    selectedIndex?: number;
    /** Only a focused list responds to the keyboard. Default false. */
    focused?: boolean;
    /** Moving past either end wraps to the other. Default false. */
    wrapSelection?: boolean;
    /** Rows moved by shift+up / shift+down. Default 5. */
    fastScrollStep?: number;
    /** Background of the selected row. */
    selectedBackgroundColor?: string;
  };
  Blocks: {
    /** Renders one row. */
    default: [item: T, selected: boolean, index: number];
  };
  /**
   * The root `<ScrollBox>`. Use `{{on "change"}}` and `{{on "select"}}` here;
   * both listeners receive `(index: number, item: T)`, as with `<Select>`.
   */
  Element: ScrollBoxSignature['Element'];
}

type Action =
  'up' | 'down' | 'up-fast' | 'down-fast' | 'first' | 'last' | 'select';

/** The same keys as `<Select>`, plus home and end. */
function actionFor(key: KeyEvent): Action | undefined {
  switch (key.name) {
    case 'up':
      return key.shift ? 'up-fast' : 'up';
    case 'down':
      return key.shift ? 'down-fast' : 'down';
    case 'k':
      return key.ctrl || key.meta ? undefined : 'up';
    case 'j':
      return key.ctrl || key.meta ? undefined : 'down';
    case 'home':
      return 'first';
    case 'end':
      return 'last';
    case 'return':
    case 'linefeed':
      return 'select';
  }
  return undefined;
}

function scrollBoxAround(renderable: Renderable): ScrollBoxRenderable | null {
  for (let r = renderable.parent; r; r = r.parent) {
    if (r instanceof ScrollBoxRenderable) return r;
  }
  return null;
}

/** Scroll an element's renderable into view in its nearest `<ScrollBox>`. */
function reveal(element: Element): void {
  if (!(element instanceof OpenTUIElement)) return;
  const row = element.renderable;
  if (row) scrollBoxAround(row)?.scrollChildIntoView(row);
}

/**
 * `{{revealWhen selected}}`: keeps the element in view while `selected` is
 * true, however it became selected (keys, a click, or a new `@selectedIndex`).
 */
const revealManager: ModifierManager<{ element?: Element }> = {
  capabilities: capabilities('3.22'),
  createModifier: () => ({}),
  installModifier(state, element, args) {
    state.element = element;
    if (args.positional[0]) reveal(element);
  },
  updateModifier(state, args) {
    if (args.positional[0] && state.element) reveal(state.element);
  },
  destroyModifier(state) {
    state.element = undefined;
  },
};

const revealWhen = setModifierManager(
  () => revealManager,
  {},
) as unknown as ModifierLike<{
  Element: Element;
  Args: { Positional: [selected: boolean] };
}>;

/**
 * A keyboard-navigable list, like `<Select>`, whose rows are whatever the
 * block renders: colored spans, several lines, other components.
 *
 *   <SelectList
 *     @items={{this.tests}}
 *     @focused={{true}}
 *     {{on "change" this.preview}}
 *     {{on "select" this.open}}
 *     as |test selected|
 *   >
 *     <Text><Span @fg={{test.color}}>{{test.icon}}</Span> {{test.name}}</Text>
 *   </SelectList>
 *
 * Keys (when `@focused`): up/k, down/j, shift+up/down to move faster,
 * home/end, and enter to select. Clicking a row selects it too.
 */
export default class SelectList<T> extends Component<SelectListSignature<T>> {
  /** A keyboard move, and the `@selectedIndex` it was made from. */
  @tracked private moved: { index: number; from: number | undefined } | null =
    null;

  private scrollBox: ScrollBoxRenderable | null = null;

  constructor(owner: Owner, args: SelectListSignature<T>['Args']) {
    super(owner, args);
    useKeyboard(this, this.handleKey);
  }

  get selectedIndex(): number {
    const { items, selectedIndex } = this.args;
    const index =
      this.moved && this.moved.from === selectedIndex
        ? this.moved.index
        : (selectedIndex ?? 0);
    return Math.min(Math.max(index, 0), Math.max(items.length - 1, 0));
  }

  get selectedBackgroundColor(): string {
    return this.args.selectedBackgroundColor ?? '#334155';
  }

  isSelected = (index: number): boolean => index === this.selectedIndex;

  rowBackground = (index: number): string =>
    this.isSelected(index) ? this.selectedBackgroundColor : 'transparent';

  setScrollBox = (scrollBox: ScrollBoxRenderable) => {
    this.scrollBox = scrollBox;
  };

  handleKey = (key: KeyEvent) => {
    if (!this.args.focused || this.args.items.length === 0) return;
    const action = actionFor(key);
    if (!action) return;

    const last = this.args.items.length - 1;
    const current = this.selectedIndex;
    const step = this.args.fastScrollStep ?? 5;

    switch (action) {
      case 'select':
        this.emit('select', current);
        return;
      case 'first':
        return this.moveTo(0);
      case 'last':
        return this.moveTo(last);
      case 'up':
      case 'up-fast': {
        const next = current - (action === 'up' ? 1 : step);
        if (next >= 0) return this.moveTo(next);
        return this.moveTo(
          this.args.wrapSelection && action === 'up' ? last : 0,
        );
      }
      case 'down':
      case 'down-fast': {
        const next = current + (action === 'down' ? 1 : step);
        if (next <= last) return this.moveTo(next);
        return this.moveTo(
          this.args.wrapSelection && action === 'down' ? 0 : last,
        );
      }
    }
  };

  handleRowClick = (index: number) => {
    this.moveTo(index);
  };

  private moveTo(index: number): void {
    if (index === this.selectedIndex) return;
    this.moved = { index, from: this.args.selectedIndex };
    this.emit('change', index);
  }

  private emit(event: 'change' | 'select', index: number): void {
    this.scrollBox?.emit(event, index, this.args.items[index]);
  }

  <template>
    <ScrollBox
      @flexGrow={{1}}
      @scrollY={{true}}
      @scrollX={{false}}
      {{ref this.setScrollBox}}
      ...attributes
    >
      {{#each @items as |item index|}}
        <Box
          @flexShrink={{0}}
          @backgroundColor={{this.rowBackground index}}
          {{revealWhen (this.isSelected index)}}
          {{on "mousedown" (fn this.handleRowClick index)}}
        >
          {{yield item (this.isSelected index) index}}
        </Box>
      {{/each}}
    </ScrollBox>
  </template>
}
