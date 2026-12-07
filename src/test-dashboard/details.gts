import Component from '@glimmer/component';
import { cached } from '@glimmer/tracking';
import type { SyntaxStyle } from '@opentui/core';
import { B, Box, Code, Diff, Span, Text } from 'opentui-ember';
import {
  STATUS_COLOR,
  STATUS_ICON,
  displayName,
  displayPath,
  formatDuration,
} from './format.gts';
import type { LogLine, TestNode } from './test-store.gts';
import { unifiedDiff } from './unified-diff.gts';

interface DetailsSignature {
  Args: {
    node: TestNode | undefined;
    syntaxStyle: SyntaxStyle;
  };
}

/** The right pane: what happened to the selected file, suite or test. */
export default class TestDetails extends Component<DetailsSignature> {
  get node() {
    return this.args.node;
  }

  get title(): string {
    return this.node ? displayName(this.node) : '';
  }

  get statusColor(): string {
    return this.node ? STATUS_COLOR[this.node.status] : '#ffffff';
  }

  get statusLine(): string {
    const node = this.node;
    if (!node) return '';
    const parts = [`${STATUS_ICON[node.status]} ${node.status}`];
    const duration = formatDuration(node.durationMs);
    if (duration) parts.push(duration);
    const location = displayPath(node.file);
    parts.push(node.line === undefined ? location : `${location}:${node.line}`);
    return parts.join(' · ');
  }

  get error() {
    return this.node?.error;
  }

  /** Assertion messages embed their own diff; we draw ours below instead. */
  get errorMessage(): string {
    const message = this.error?.message ?? '';
    return this.diff ? message.split('\n')[0]! : message;
  }

  @cached
  get diff(): { text: string; height: number } | undefined {
    const error = this.error;
    if (error?.expected === undefined || error.actual === undefined) {
      return undefined;
    }
    const text = unifiedDiff(error.expected, error.actual);
    // Header lines are not drawn; every other line is one row.
    return { text, height: text.split('\n').length - 3 };
  }

  /** stdout/stderr of the node's file: node:test captures output per file. */
  @cached
  get logs(): { line: LogLine; color: string; text: string }[] {
    let file = this.node;
    while (file?.parent) file = file.parent;
    return (file?.logs ?? []).map((line) => ({
      line,
      color: line.stream === 'stderr' ? '#f87171' : '#e2e8f0',
      text: line.text.replace(/\n$/, ''),
    }));
  }

  get logsLabel(): string {
    return this.node?.kind === 'file' ? 'Output' : 'File output';
  }

  <template>
    {{#if this.node}}
      <Box @flexDirection="column" @gap={{1}} @paddingRight={{1}}>
        <Box @flexDirection="column">
          <Text><B>{{this.title}}</B></Text>
          <Text @fg={{this.statusColor}}>{{this.statusLine}}</Text>
        </Box>

        {{#if this.error}}
          <Box @flexDirection="column">
            <Text @fg="#ef4444"><B>Error</B></Text>
            <Text @fg="#fca5a5">{{this.errorMessage}}</Text>
          </Box>

          {{#if this.diff}}
            <Box @flexDirection="column">
              <Text>
                <B>Diff</B>
                <Span @fg="#ef4444">- expected</Span>
                <Span @fg="#22c55e">+ actual</Span>
              </Text>
              <Diff
                @diff={{this.diff.text}}
                @view="unified"
                @height={{this.diff.height}}
                @showLineNumbers={{true}}
                @syntaxStyle={{@syntaxStyle}}
              />
            </Box>
          {{/if}}

          {{#if this.error.stack}}
            <Box @flexDirection="column">
              <Text><B>Stack trace</B></Text>
              <Code
                @content={{this.error.stack}}
                @syntaxStyle={{@syntaxStyle}}
                @fg="#94a3b8"
              />
            </Box>
          {{/if}}
        {{/if}}

        {{#if this.logs.length}}
          <Box @flexDirection="column">
            <Text><B>{{this.logsLabel}}</B></Text>
            {{#each this.logs as |log|}}
              <Text @fg={{log.color}}>{{log.text}}</Text>
            {{/each}}
          </Box>
        {{/if}}
      </Box>
    {{else}}
      <Text @fg="#64748b">Waiting for tests…</Text>
    {{/if}}
  </template>
}
