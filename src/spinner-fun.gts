import Component from '@glimmer/component';
import spinners, { type SpinnerName } from 'cli-spinners';
import { Box, ScrollBox, Text } from 'opentui-ember';
import Spinner from './spinner.gts';
import DebugOverlay from './debug-overlay.gts';

/**
 * Generates "split" spinner frames: the trailing spaces travel leftward
 * through the word one letter at a time, then the animation plays in reverse.
 *
 *   createSplitFrames('Loading   ') // ['Loading   ', 'Loadin g  ', ...]
 */
export function createSplitFrames(text: string): string[] {
  const word = text.trimEnd();
  const gap = text.length - word.length;
  const forward = [text];

  for (let i = word.length - 1; i >= 0; i--) {
    const before = word.slice(0, i);
    const letter = word[i];
    const after = word.slice(i + 1);
    for (let k = 1; k <= gap; k++) {
      forward.push(
        before + ' '.repeat(k) + letter + ' '.repeat(gap - k) + after,
      );
    }
  }

  return [...forward, ...forward.toReversed()];
}

/**
 * Generates "cappy" spinner frames: the word in lowercase, followed by one
 * frame per letter with just that letter capitalized.
 *
 *   createCappyFrames('wait') // ['wait', 'Wait', 'wAit', 'waIt', 'waiT']
 */
export function createCappyFrames(text: string): string[] {
  const lower = text.toLowerCase();
  const frames = [lower];

  for (let i = 0; i < lower.length; i++) {
    frames.push(
      lower.slice(0, i) + lower[i]!.toUpperCase() + lower.slice(i + 1),
    );
  }

  return frames;
}

/**
 * Generates "cappy fill" spinner frames: starting from lowercase, capitalize
 * the letters one at a time (keeping earlier ones capitalized) until the whole
 * word is uppercase, then lowercase them one at a time in the same order.
 * Characters without case (like spaces) are skipped so no frame repeats.
 *
 *   createCappyFillFrames('wait')
 *   // ['wait', 'Wait', 'WAit', 'WAIt', 'WAIT', 'wAIT', 'waIT', 'waiT']
 */
export function createCappyFillFrames(text: string): string[] {
  const chars = text.toLowerCase().split('');
  const frames = [chars.join('')];

  for (const toUpper of [true, false]) {
    for (let i = 0; i < chars.length; i++) {
      const c = chars[i]!;
      const next = toUpper ? c.toUpperCase() : c.toLowerCase();
      if (next === c) continue;
      chars[i] = next;
      frames.push(chars.join(''));
    }
  }

  // The last frame would be all lowercase again, which is the first frame.
  if (frames.length > 1) frames.pop();
  return frames;
}

export default class App extends Component {
  names = Object.keys(spinners) as SpinnerName[];

  customs = [
    {
      name: 'cappy',
      frames: createCappyFrames('now loading'),
      interval: 200,
    },
    {
      name: 'cappy fill',
      frames: createCappyFillFrames('now loading'),
      interval: 100,
    },
    { name: 'split', frames: createSplitFrames('Loading     ') },
  ];

  get total() {
    return this.names.length + this.customs.length;
  }

  <template>
    <DebugOverlay />
    <Box @style={{hash flexDirection="column" width="100%" height="100%"}}>
      <Text @style={{hash flexShrink=0}}>
        Spinners ({{this.total}}) · scroll with the arrow keys or mouse wheel
      </Text>
      <ScrollBox @focused={{true}} @style={{hash flexGrow=1}}>
        <Box @style={{hash flexDirection="row" flexWrap="wrap" width="100%"}}>
          {{#each this.names as |name|}}
            <Box @style={{hash flexDirection="column" width=40 marginBottom=1}}>
              <Spinner @name={{name}} @color="#00ff00" />
              <Text>{{name}}</Text>
            </Box>
          {{/each}}
          {{#each this.customs as |custom|}}
            <Box @style={{hash flexDirection="column" width=40 marginBottom=1}}>
              <Spinner
                @frames={{custom.frames}}
                @interval={{custom.interval}}
                @color="#00ff00"
              />
              <Text>custom: {{custom.name}}</Text>
            </Box>
          {{/each}}
        </Box>
      </ScrollBox>
    </Box>
  </template>
}
