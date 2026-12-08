import Component from '@glimmer/component';
import { cached } from '@glimmer/tracking';
import { B, Box, Span, Text } from 'opentui-ember';
import { STATUS_COLOR, formatDuration } from './format.gts';
import type { TestStore } from './test-store.gts';

interface HeaderSignature {
  Args: {
    store: TestStore;
    failuresOnly: boolean;
    query: string;
  };
}

const RUN_STATE_LABEL = {
  idle: 'done',
  running: 'running',
  watching: 'watching',
  aborted: 'stopped',
} as const;

export default class DashboardHeader extends Component<HeaderSignature> {
  colors = STATUS_COLOR;

  @cached
  get summary() {
    const { counts, fileProgress, durationMs, runState } = this.args.store;
    return {
      passed: `✔ Passed ${counts.passed}`,
      failed: `✖ Failed ${counts.failed}`,
      skipped: `○ Skipped ${counts.skipped}`,
      remaining: `◐ Remaining ${counts.remaining}`,
      files: `· Files ${fileProgress.done}/${fileProgress.total}`,
      duration: `⏱ ${formatDuration(durationMs) || '0ms'}`,
      state: RUN_STATE_LABEL[runState],
    };
  }

  @cached
  get filterBadge(): string {
    const parts: string[] = [];
    if (this.args.failuresOnly) parts.push('failures only');
    const query = this.args.query.trim();
    if (query) parts.push(`name ~ "${query}"`);
    return parts.length ? `[filter: ${parts.join(', ')}]` : '';
  }

  <template>
    <Box
      @border={{true}}
      @borderStyle="rounded"
      @borderColor="#475569"
      @height={{3}}
      @flexShrink={{0}}
      @flexDirection="row"
      @justifyContent="space-between"
      @paddingLeft={{1}}
      @paddingRight={{1}}
    >
      <Text>
        <B>node:test</B>
        <Span @fg={{this.colors.passed}}>{{this.summary.passed}}</Span>
        <Span @fg={{this.colors.failed}}>{{this.summary.failed}}</Span>
        <Span @fg={{this.colors.skipped}}>{{this.summary.skipped}}</Span>
        <Span @fg={{this.colors.running}}>{{this.summary.remaining}}</Span>
        <Span @fg="#cbd5e1">{{this.summary.files}}</Span>
        <Span @fg="#cbd5e1">{{this.summary.duration}}</Span>
        <Span @fg="#64748b">({{this.summary.state}})</Span>
      </Text>
      <Text @fg="#f472b6">{{this.filterBadge}}</Text>
    </Box>
  </template>
}
