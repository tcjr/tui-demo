import type { TOC } from '@ember/component/template-only';
import { Span, Text } from 'opentui-ember';
import { STAT_MAX } from './fighters.gts';

export interface StatBarSignature {
  Args: {
    label: string;
    /** Rating from 1 to STAT_MAX. */
    rating: number;
    color: string;
    detail?: string;
  };
}

const filled = (rating: number) => '█'.repeat(rating);
const empty = (rating: number) => '░'.repeat(Math.max(0, STAT_MAX - rating));
const padLabel = (label: string) => label.padEnd(8);

/** `SPEED   ███████░░░  3.8–6.2 c/s` */
const StatBar: TOC<StatBarSignature> = <template>
  {{! prettier-ignore }}
  <Text @fg="#94a3b8"><Span @fg="#cbd5e1">{{padLabel @label}}</Span><Span @fg={{@color}}>{{filled @rating}}</Span><Span @fg="#334155">{{empty @rating}}</Span>{{#if @detail}}<Span @fg="#64748b">  {{@detail}}</Span>{{/if}}</Text>
</template>;

export default StatBar;
