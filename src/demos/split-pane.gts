import type Owner from '@ember/owner';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import {
  BoxRenderable,
  type BorderSides,
  type KeyEvent,
  type Renderable,
} from '@opentui/core';
import {
  B,
  Box,
  Span,
  Text,
  on,
  useKeyboard,
  useRenderer,
} from 'opentui-ember';
import DebugOverlay from '../components/debug-overlay.gts';
import SelectList from '../components/select-list.gts';
import SplitPane, {
  EmberSplitPaneRenderable,
  captureLayout,
  paneMovement,
  paneNavigator,
  type PaneNavigator,
  type SplitDirection,
  type SplitPaneRenderable,
} from '../components/split-pane.gts';

const HEADER_BORDER: BorderSides[] = ['bottom'];

const DEFAULT_OUTER_SIZES = [26, 53] as const;
const DEFAULT_INNER_SIZES = [13, 6] as const;
const WORKSPACE_PANE_IDS = new Set(['explorer', 'editor', 'inspector']);

interface WorkspaceFile {
  readonly id: string;
  readonly name: string;
  readonly badge: string;
  readonly color: string;
  readonly lines?: readonly string[];
}

const WORKSPACE_FILES: readonly WorkspaceFile[] = [
  {
    id: 'split-pane',
    name: 'split-pane.gts',
    badge: 'GTS',
    color: '#38bdf8',
    lines: [
      "import SplitPane, { paneNavigator, paneMovement } from './components/split-pane.gts';",
      '',
      '<SplitPane',
      '  @direction="horizontal"',
      '  @gutterColor="#475569"',
      '  {{on "sizes-change" this.handleResize}}',
      '  {{paneNavigator onFocusChange=this.onFocus}}',
      '  {{paneMovement modifier="ctrl"}}',
      '  as |outer|',
      '>',
      '  <outer.Pane @id="explorer" @size={{26}} @minSize={{16}} @focusable={{true}}>',
      '    ...sidebar...',
      '  </outer.Pane>',
      '  <outer.Split @direction="vertical" @minSize={{24}} as |inner|>',
      '    <inner.Pane @id="editor" @size={{13}} @minSize={{5}} @focusable={{true}} />',
      '    <inner.Pane @id="inspector" @minSize={{4}} @focusable={{true}} />',
      '  </outer.Split>',
      '</SplitPane>',
    ],
  },
  {
    id: 'layout',
    name: 'layout.json',
    badge: 'LIVE',
    color: '#22c55e',
  },
  {
    id: 'keybindings',
    name: 'keybindings.md',
    badge: 'DOC',
    color: '#facc15',
    lines: [
      '# Split Pane Controls',
      '',
      'Mouse:',
      '  • Drag any gutter line to resize adjacent panes',
      '  • Ctrl + drag a pane to reorder or swap across splits',
      '  • Click any file in Explorer to preview it here',
      '',
      'Keyboard:',
      '  • Tab / Shift+Tab  Cycle focus between panes',
      '  • [ / ] or - / +   Shrink / grow focused pane',
      '  • Alt + Arrows     Reorder or swap focused pane',
      '  • ↑↓ / j k         Select file when Explorer is focused',
      '  • g                Toggle gutter visibility (still draggable)',
      '  • d                Flip outer/inner split directions',
      '  • p                Toggle Inspector pane (conditional {{#if}})',
      '  • r                Reset sizes, direction, and panes',
    ],
  },
  {
    id: 'notes',
    name: 'architecture.txt',
    badge: 'TXT',
    color: '#c084fc',
    lines: [
      'How opentui-split is wrapped for Ember:',
      '',
      '1. EmberSplitPaneRenderable extends SplitPaneRenderable:',
      '   • Bridges onSizesChange -> EventEmitter "sizes-change" for {{on}}',
      '   • Syncs generated gutter IDs when @id is applied after mount',
      '   • Adds configurePane(), resizeGutter(), and resizePane()',
      '',
      '2. <SplitPane> & <Pane> components:',
      '   • Value-compares @sizes/@minSizes so re-renders preserve drags',
      '   • Yields contextual <split.Pane> and <split.Split> components',
      '   • Detaches safely on destroy even after cross-split swaps',
      '',
      '3. {{paneNavigator}} & {{paneMovement}} modifiers:',
      '   • Scoped to the attached SplitPane subtree',
      '   • Auto-disposed on teardown with zero listener leaks',
    ],
  },
];

function formatSizes(sizes: readonly number[]): string {
  return sizes.length > 0 ? `[${sizes.join(', ')}]` : '[]';
}

export default class SplitPaneDemo extends Component {
  @tracked outerDirection: SplitDirection = 'horizontal';
  @tracked guttersVisible = true;
  @tracked showInspector = true;
  @tracked selectedFileIndex = 0;
  @tracked focusedPaneId = 'explorer';
  @tracked outerSizes: number[] = [...DEFAULT_OUTER_SIZES];
  @tracked innerSizes: number[] = [...DEFAULT_INNER_SIZES];
  @tracked events: readonly string[] = [
    'Ready — drag gutters, press Tab, or use [ ] to resize',
  ];
  @tracked layoutRevision = 0;

  files = WORKSPACE_FILES;
  headerBorder = HEADER_BORDER;

  private renderer = useRenderer(this);
  private outerSplit: EmberSplitPaneRenderable | null = null;
  private innerSplit: EmberSplitPaneRenderable | null = null;
  private navigator: PaneNavigator | null = null;
  private initializedFocus = false;

  constructor(owner: Owner, args: object) {
    super(owner, args);
    useKeyboard(this, this.handleKey);
  }

  get innerDirection(): SplitDirection {
    return this.outerDirection === 'horizontal' ? 'vertical' : 'horizontal';
  }

  get isExplorerFocused(): boolean {
    return this.focusedPaneId === 'explorer';
  }

  get selectedFile(): WorkspaceFile {
    return WORKSPACE_FILES[this.selectedFileIndex] ?? WORKSPACE_FILES[0]!;
  }

  get editorLines(): readonly string[] {
    const file = this.selectedFile;
    if (file.lines) return file.lines;

    // Depend on live layout state so layout.json updates automatically.
    void this.layoutRevision;
    void this.outerDirection;
    void this.showInspector;
    void this.outerSizes;
    void this.innerSizes;

    if (!this.outerSplit || this.outerSplit.isDestroyed) {
      return ['{ /* waiting for layout */ }'];
    }
    const snapshot = captureLayout(this.outerSplit);
    return JSON.stringify(snapshot, null, 2).split('\n');
  }

  get explorerTitle(): string {
    const size = this.outerSizes[0];
    return size !== undefined ? `Explorer (${size})` : 'Explorer';
  }

  get editorTitle(): string {
    const size = this.innerSizes[0];
    const name = this.selectedFile.name;
    return size !== undefined ? `${name} (${size})` : name;
  }

  get inspectorTitle(): string {
    const size = this.innerSizes[1];
    return size !== undefined ? `Inspector (${size})` : 'Inspector';
  }

  get sizesSummary(): string {
    return `outer ${this.outerDirection} ${formatSizes(this.outerSizes)} · inner ${this.innerDirection} ${formatSizes(this.innerSizes)}`;
  }

  isWorkspacePane = (renderable: Renderable): boolean => {
    return WORKSPACE_PANE_IDS.has(renderable.id);
  };

  setOuterSplit = (split: EmberSplitPaneRenderable) => {
    this.outerSplit = split;
    this.layoutRevision++;
  };

  setInnerSplit = (split: EmberSplitPaneRenderable) => {
    this.innerSplit = split;
    this.layoutRevision++;
  };

  setNavigator = (navigator: PaneNavigator) => {
    this.navigator = navigator;
    if (!this.initializedFocus) {
      this.initializedFocus = true;
      queueMicrotask(() => {
        if (
          !this.renderer.isDestroyed &&
          !this.renderer.currentFocusedRenderable
        ) {
          this.navigator?.focusPane(0);
        }
      });
    }
  };

  handleFocusChange = (current: Renderable) => {
    this.focusedPaneId = current.id;
    this.recordEvent(`Focus -> ${current.id}`);
  };

  handleOuterSizes = (sizes: number[]) => {
    this.outerSizes = sizes;
    this.layoutRevision++;
    this.recordEvent(`Resized outer -> ${formatSizes(sizes)}`);
  };

  handleInnerSizes = (sizes: number[]) => {
    this.innerSizes = sizes;
    this.layoutRevision++;
    this.recordEvent(`Resized inner -> ${formatSizes(sizes)}`);
  };

  handleReorder = (split: SplitPaneRenderable, from: number, to: number) => {
    this.layoutRevision++;
    this.recordEvent(`Reordered ${split.id}: #${from + 1} -> #${to + 1}`);
  };

  handleSwap = (first: BoxRenderable, second: BoxRenderable) => {
    this.layoutRevision++;
    this.recordEvent(`Swapped ${first.id} <-> ${second.id}`);
  };

  handleSelectFile = (index: number) => {
    this.selectedFileIndex = index;
    const explorer = this.outerSplit?.findDescendantById('explorer');
    if (explorer && this.renderer.currentFocusedRenderable !== explorer) {
      this.navigator?.focusPane(explorer);
    }
  };

  handleKey = (key: KeyEvent) => {
    if (key.ctrl || key.meta || key.option) return;

    if (key.name === '[' || key.name === '-') {
      this.resizeFocusedPane(-2);
    } else if (key.name === ']' || key.name === '+' || key.name === '=') {
      this.resizeFocusedPane(2);
    } else if (key.name === 'g') {
      this.guttersVisible = !this.guttersVisible;
      this.recordEvent(
        `Gutters ${this.guttersVisible ? 'visible' : 'hidden (still draggable)'}`,
      );
    } else if (key.name === 'd') {
      this.outerDirection =
        this.outerDirection === 'horizontal' ? 'vertical' : 'horizontal';
      if (this.outerDirection === 'vertical') {
        if (this.outerSplit && !this.outerSplit.isDestroyed) {
          this.outerSplit.sizes = [8, 16];
          this.outerSizes = this.outerSplit.sizes;
        }
        if (this.innerSplit && !this.innerSplit.isDestroyed) {
          this.innerSplit.sizes = [54, 45];
          this.innerSizes = this.innerSplit.sizes;
        }
      } else {
        if (this.outerSplit && !this.outerSplit.isDestroyed) {
          this.outerSplit.sizes = [...DEFAULT_OUTER_SIZES];
          this.outerSizes = this.outerSplit.sizes;
        }
        if (this.innerSplit && !this.innerSplit.isDestroyed) {
          this.innerSplit.sizes = [...DEFAULT_INNER_SIZES];
          this.innerSizes = this.innerSplit.sizes;
        }
      }
      this.layoutRevision++;
      this.recordEvent(`Direction -> outer ${this.outerDirection}`);
    } else if (key.name === 'p') {
      this.showInspector = !this.showInspector;
      this.layoutRevision++;
      this.recordEvent(
        `Inspector pane ${this.showInspector ? 'shown' : 'hidden'}`,
      );
    } else if (key.name === 'r') {
      this.resetLayout();
    }
  };

  private resizeFocusedPane(delta: number): void {
    const focused =
      this.renderer.currentFocusedRenderable ??
      this.outerSplit?.findDescendantById(this.focusedPaneId);
    if (!(focused instanceof BoxRenderable)) return;

    const parent = focused.parent;
    if (parent instanceof EmberSplitPaneRenderable) {
      if (parent.resizePane(focused, delta)) {
        return;
      }
      // If this pane is the only child in its nested split, resize that split
      // within its own parent split instead.
      if (parent.parent instanceof EmberSplitPaneRenderable) {
        parent.parent.resizePane(parent, delta);
      }
    }
  }

  private resetLayout(): void {
    this.outerDirection = 'horizontal';
    this.guttersVisible = true;
    this.showInspector = true;
    if (this.outerSplit && !this.outerSplit.isDestroyed) {
      this.outerSplit.sizes = [...DEFAULT_OUTER_SIZES];
      this.outerSizes = this.outerSplit.sizes;
    }
    if (this.innerSplit && !this.innerSplit.isDestroyed) {
      this.innerSplit.sizes = [...DEFAULT_INNER_SIZES];
      this.innerSizes = this.innerSplit.sizes;
    }
    this.layoutRevision++;
    this.recordEvent('Reset layout to defaults');
  }

  private recordEvent(entry: string): void {
    this.events = [entry, ...this.events].slice(0, 5);
  }

  <template>
    <DebugOverlay />
    <Box @flexDirection="column" @width="100%" @height="100%">
      <Box
        @backgroundColor="#1e293b"
        @border={{this.headerBorder}}
        @borderColor="#64748b"
        @flexDirection="column"
        @flexShrink={{0}}
        @paddingLeft={{1}}
        @paddingRight={{1}}
      >
        {{! prettier-ignore }}
        <Text>
          <B>Split Pane</B><Span @fg="#94a3b8"> · Resizable nested panes wrapping opentui-split · focused: </Span><Span @fg="#38bdf8">{{this.focusedPaneId}}</Span>
        </Text>
        {{! prettier-ignore }}
        <Text @fg="#94a3b8">
          <Span @fg="#38bdf8">Tab</Span> focus · <Span @fg="#38bdf8">drag/[ ]</Span> resize · <Span @fg="#38bdf8">Alt+←↑↓→</Span> move · <Span @fg="#38bdf8">g</Span> gutters ({{if this.guttersVisible "on" "off"}}) · <Span @fg="#38bdf8">d</Span> {{this.outerDirection}} · <Span @fg="#38bdf8">p</Span> panel ({{if this.showInspector "on" "off"}}) · <Span @fg="#38bdf8">r</Span> reset
        </Text>
      </Box>

      <SplitPane
        @id="workspace-outer"
        @direction={{this.outerDirection}}
        @width="100%"
        @flexGrow={{1}}
        @minHeight={{0}}
        @gutterColor="#475569"
        @gutterVisible={{this.guttersVisible}}
        @ref={{this.setOuterSplit}}
        {{on "sizes-change" this.handleOuterSizes}}
        {{paneNavigator
          isPane=this.isWorkspacePane
          onFocusChange=this.handleFocusChange
          onReady=this.setNavigator
        }}
        {{paneMovement
          modifier="ctrl"
          isPane=this.isWorkspacePane
          onReorder=this.handleReorder
          onSwap=this.handleSwap
        }}
        as |outer|
      >
        <outer.Pane
          @id="explorer"
          @size={{26}}
          @minSize={{14}}
          @focusable={{true}}
          @border={{true}}
          @borderStyle="rounded"
          @borderColor="#475569"
          @focusedBorderColor="#38bdf8"
          @title={{this.explorerTitle}}
          @flexDirection="column"
        >
          <SelectList
            @items={{this.files}}
            @selectedIndex={{this.selectedFileIndex}}
            @focused={{this.isExplorerFocused}}
            @wrapSelection={{true}}
            {{on "change" this.handleSelectFile}}
            {{on "select" this.handleSelectFile}}
            as |file selected|
          >
            {{! prettier-ignore }}
            <Text @paddingLeft={{1}}>
              <Span @fg={{if selected "#38bdf8" "#64748b"}}>{{if selected "▶" " "}}</Span> <Span @fg={{file.color}}>{{file.badge}}</Span> <Span @fg={{if selected "#ffffff" "#cbd5e1"}}>{{file.name}}</Span>
            </Text>
          </SelectList>
        </outer.Pane>

        <outer.Split
          @id="workspace-inner"
          @direction={{this.innerDirection}}
          @minSize={{24}}
          @gutterColor="#475569"
          @gutterVisible={{this.guttersVisible}}
          @ref={{this.setInnerSplit}}
          {{on "sizes-change" this.handleInnerSizes}}
          as |inner|
        >
          <inner.Pane
            @id="editor"
            @size={{13}}
            @minSize={{5}}
            @focusable={{true}}
            @border={{true}}
            @borderStyle="rounded"
            @borderColor="#475569"
            @focusedBorderColor="#38bdf8"
            @title={{this.editorTitle}}
            @flexDirection="column"
            @paddingLeft={{1}}
            @paddingRight={{1}}
          >
            {{#each this.editorLines as |line|}}
              <Text
                @fg="#e2e8f0"
                @flexShrink={{0}}
                @wrapMode="none"
              >{{line}}</Text>
            {{/each}}
          </inner.Pane>

          {{#if this.showInspector}}
            <inner.Pane
              @id="inspector"
              @minSize={{4}}
              @focusable={{true}}
              @border={{true}}
              @borderStyle="rounded"
              @borderColor="#475569"
              @focusedBorderColor="#38bdf8"
              @title={{this.inspectorTitle}}
              @flexDirection="column"
              @paddingLeft={{1}}
              @paddingRight={{1}}
            >
              <Text @fg="#38bdf8" @flexShrink={{0}}>{{this.sizesSummary}}</Text>
              {{#each this.events as |entry index|}}
                <Text @fg={{if index "#64748b" "#cbd5e1"}} @flexShrink={{0}}>
                  •
                  {{entry}}
                </Text>
              {{/each}}
            </inner.Pane>
          {{/if}}
        </outer.Split>
      </SplitPane>
    </Box>
  </template>
}
