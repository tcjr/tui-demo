import Component from '@glimmer/component';
import { cached, tracked } from '@glimmer/tracking';
import { registerDestructor } from '@ember/destroyable';
import type Owner from '@ember/owner';
import { SyntaxStyle, type KeyEvent } from '@opentui/core';
import {
  Box,
  Input,
  ScrollBox,
  Span,
  Text,
  on,
  useKeyboard,
  useRenderer,
} from 'opentui-ember';
import TestDetails from './details.gts';
import DashboardHeader from './header.gts';
import SelectList from '../components/select-list.gts';
import { toRow, type Row } from './format.gts';
import type { RunController } from './runner.gts';
import type { TestNode, TestStore } from './test-store.gts';

interface DashboardSignature {
  Args: {
    store: TestStore;
    /** Restarts and stops the underlying `run()`; omitted in tests. */
    controller?: RunController;
  };
}

/**
 * Interactive node:test dashboard.
 *
 *   ↑/↓ or j/k  move through the test list
 *   f           toggle failures-only
 *   /           filter by test name (enter keeps it, esc clears it)
 *   r           abort and restart the run
 *   q           stop the run and quit
 */
export default class TestDashboard extends Component<DashboardSignature> {
  @tracked failuresOnly = false;
  @tracked query = '';
  @tracked searching = false;
  @tracked selectedKey: string | undefined = undefined;

  renderer = useRenderer(this);
  syntaxStyle = SyntaxStyle.create(this.renderer.nativeScene);

  constructor(owner: Owner, args: DashboardSignature['Args']) {
    super(owner, args);
    useKeyboard(this, this.handleKey);
    // Ctrl-C or `q` both destroy the renderer, which tears this component
    // down: make sure the test stream (and its watcher) goes with it.
    registerDestructor(this, () => {
      this.args.controller?.stop();
      this.syntaxStyle.destroy();
    });
  }

  get store() {
    return this.args.store;
  }

  /** Nodes shown in the left pane, with the ancestors of every match. */
  @cached
  get rows(): TestNode[] {
    const nodes = this.store.allNodes;
    const query = this.query.trim().toLowerCase();
    if (!this.failuresOnly && !query) return nodes;

    const keep = new Set<TestNode>();
    for (const node of nodes) {
      if (node.kind === 'file') continue;
      if (this.failuresOnly && node.status !== 'failed') continue;
      if (query && !node.name.toLowerCase().includes(query)) continue;
      for (let n: TestNode | null = node; n; n = n.parent) keep.add(n);
    }
    return nodes.filter((node) => keep.has(node));
  }

  @cached
  get listRows(): Row[] {
    return this.rows.map(toRow);
  }

  get selectedIndex(): number {
    const index = this.rows.findIndex((node) => node.key === this.selectedKey);
    return Math.max(index, 0);
  }

  get selected(): TestNode | undefined {
    return this.rows[this.selectedIndex];
  }

  get listFocused(): boolean {
    return !this.searching;
  }

  get listTitle(): string {
    return `Tests (${this.rows.length})`;
  }

  get filterPlaceholder(): string {
    return this.searching ? 'type to filter by name…' : 'press / to filter';
  }

  handleSelectChange = (index: number) => {
    this.selectedKey = this.rows[index]?.key;
  };

  handleQueryInput = (value: string) => {
    this.query = value;
  };

  handleKey = (key: KeyEvent) => {
    if (this.searching) {
      // The focused <Input> takes every other key.
      if (key.name === 'escape') {
        this.query = '';
        this.searching = false;
      } else if (key.name === 'return' || key.name === 'enter') {
        this.searching = false;
      }
      return;
    }

    if (key.ctrl || key.meta) return;

    if (key.name === 'f') {
      this.failuresOnly = !this.failuresOnly;
    } else if (key.name === '/' || key.sequence === '/') {
      this.searching = true;
    } else if (key.name === 'escape') {
      this.failuresOnly = false;
      this.query = '';
    } else if (key.name === 'r') {
      this.selectedKey = undefined;
      this.args.controller?.restart();
    } else if (key.name === 'q') {
      this.args.controller?.stop();
      this.renderer.destroy();
    }
  };

  <template>
    <Box @flexDirection="column" @width="100%" @height="100%">
      <DashboardHeader
        @store={{this.store}}
        @failuresOnly={{this.failuresOnly}}
        @query={{this.query}}
      />

      <Box @flexDirection="row" @flexGrow={{1}}>
        <Box
          @title={{this.listTitle}}
          @border={{true}}
          @borderStyle="rounded"
          @borderColor="#475569"
          @width="40%"
          @flexShrink={{0}}
        >
          <SelectList
            @items={{this.listRows}}
            @selectedIndex={{this.selectedIndex}}
            @focused={{this.listFocused}}
            {{on "change" this.handleSelectChange}}
            as |row selected|
          >
            {{! prettier-ignore }}
            <Text
              @paddingLeft={{row.indent}}
              @wrapMode="none"
              @truncate={{true}}
              @fg={{if selected "#ffffff" "#e2e8f0"}}
            >
              <Span @fg={{row.color}}>{{row.icon}}</Span> {{row.name}} <Span @fg="#64748b">{{row.duration}}</Span>
            </Text>
          </SelectList>
        </Box>

        <Box
          @title="Details"
          @border={{true}}
          @borderStyle="rounded"
          @borderColor="#475569"
          @flexGrow={{1}}
        >
          <ScrollBox @flexGrow={{1}} @paddingLeft={{1}}>
            <TestDetails
              @node={{this.selected}}
              @syntaxStyle={{this.syntaxStyle}}
            />
          </ScrollBox>
        </Box>
      </Box>

      <Box
        @border={{true}}
        @borderStyle="rounded"
        @borderColor={{if this.searching "#eab308" "#475569"}}
        @height={{3}}
        @flexShrink={{0}}
        @flexDirection="row"
        @paddingLeft={{1}}
      >
        <Text @fg="#eab308" @flexShrink={{0}} @whiteSpace="pre">/ </Text>
        <Input
          @value={{this.query}}
          @placeholder={{this.filterPlaceholder}}
          @focused={{this.searching}}
          @flexGrow={{1}}
          {{on "input" this.handleQueryInput}}
        />
      </Box>

      <Text @fg="#64748b" @flexShrink={{0}}>
        <Span @fg="#94a3b8">↑↓/jk</Span>
        move
        <Span @fg="#94a3b8">f</Span>
        failures only
        <Span @fg="#94a3b8">/</Span>
        filter
        <Span @fg="#94a3b8">esc</Span>
        clear
        <Span @fg="#94a3b8">r</Span>
        restart
        <Span @fg="#94a3b8">q</Span>
        quit
      </Text>
    </Box>
  </template>
}
