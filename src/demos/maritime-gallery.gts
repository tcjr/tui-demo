import type Owner from '@ember/owner';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import type { KeyEvent } from '@opentui/core';
import {
  B,
  Box,
  I,
  Span,
  Text,
  on,
  useKeyboard,
  useTerminalDimensions,
  type TerminalDimensions,
} from 'opentui-ember';
import SelectList from '../components/select-list.gts';
import {
  FISH_PALETTES,
  type FishPalette,
  type FishSizeTier,
} from '../components/aquarium.gts';
import FishStage from '../components/maritime-gallery/fish-stage.gts';
import {
  buildRoster,
  paletteLabel,
  signaturePaletteIndex,
  type Fighter,
} from '../components/maritime-gallery/fighters.gts';
import StatBar from '../components/maritime-gallery/stat-bar.gts';
import DebugOverlay from '../components/debug-overlay.gts';

const TIER_COLORS: Record<FishSizeTier, string> = {
  tiny: '#a3e635',
  small: '#38bdf8',
  medium: '#c084fc',
  large: '#f59e0b',
};

/** Below this terminal width, stat bars drop their raw numbers. */
const COMPACT_WIDTH = 96;

const tierColor = (tier: FishSizeTier) => TIER_COLORS[tier];
const upper = (text: string) => text.toUpperCase();

/**
 * "Choose your fighter" gallery of the aquarium's fish: a scrolling roster on
 * the left, and on the right the selected fish swimming on a stage beside its
 * stats, special move and lore. ←/→ cycles a fish's colors.
 */
export default class MaritimeGalleryDemo extends Component {
  roster: readonly Fighter[] = buildRoster();
  palettes = FISH_PALETTES;

  @tracked selectedIndex = 0;
  /** Chosen FISH_PALETTES index per fighter id; unset means its signature. */
  @tracked paletteChoices: Readonly<Record<string, number>> = {};

  private dims: TerminalDimensions;

  constructor(owner: Owner, args: object) {
    super(owner, args);
    this.dims = useTerminalDimensions(this);
    useKeyboard(this, this.handleKey);
  }

  get isCompact(): boolean {
    return this.dims.width < COMPACT_WIDTH;
  }

  get fighter(): Fighter {
    return this.roster[this.selectedIndex]!;
  }

  paletteIndexFor = (fighter: Fighter): number =>
    this.paletteChoices[fighter.id] ?? signaturePaletteIndex(fighter);

  paletteFor = (fighter: Fighter): FishPalette =>
    this.palettes[this.paletteIndexFor(fighter)]!;

  /** Roster icons light up in the fish's colors only when selected. */
  iconColorFor = (fighter: Fighter, selected: boolean): string =>
    selected ? this.paletteFor(fighter).body : '#475569';

  get palette(): FishPalette {
    return this.paletteFor(this.fighter);
  }

  get paletteName(): string {
    return paletteLabel(this.palette);
  }

  get paletteNumber(): number {
    return this.paletteIndexFor(this.fighter) + 1;
  }

  handleSelectionChange = (index: number) => {
    this.selectedIndex = index;
  };

  cyclePalette(step: 1 | -1): void {
    const count = this.palettes.length;
    const next = (this.paletteIndexFor(this.fighter) + step + count) % count;
    this.paletteChoices = { ...this.paletteChoices, [this.fighter.id]: next };
  }

  handleKey = (key: KeyEvent) => {
    if (key.ctrl || key.meta) return;
    if (key.name === 'left' || key.name === 'h') {
      this.cyclePalette(-1);
    } else if (key.name === 'right' || key.name === 'l') {
      this.cyclePalette(1);
    }
  };

  <template>
    <Box @flexDirection="column" @width="100%" @height="100%">
      <Box
        @backgroundColor="#0b1f33"
        @flexDirection="row"
        @justifyContent="space-between"
        @height={{1}}
        @flexShrink={{0}}
        @paddingLeft={{1}}
        @paddingRight={{1}}
      >
        {{! prettier-ignore }}
        <Text @fg="#e2e8f0"><B>Maritime Gallery</B><Span @fg="#7dd3fc"> · choose your fish</Span></Text>
        <Text @fg="#7dd3fc">{{this.roster.length}} species</Text>
      </Box>

      <Box @flexDirection="row" @flexGrow={{1}} @minHeight={{0}}>
        <Box
          @title="Roster"
          @border={{true}}
          @borderStyle="rounded"
          @borderColor="#334155"
          @width={{22}}
          @flexShrink={{0}}
        >
          <SelectList
            @items={{this.roster}}
            @selectedIndex={{this.selectedIndex}}
            @focused={{true}}
            @wrapSelection={{true}}
            @selectedBackgroundColor="#1e3a5f"
            {{on "change" this.handleSelectionChange}}
            as |fighter selected|
          >
            <Box @flexDirection="column" @padding={{1}}>
              {{! prettier-ignore }}
              <Text @fg={{if selected "#ffffff" "#cbd5e1"}}><Span @fg="#facc15">{{if selected "▶ " "  "}}</Span><B>{{fighter.name}}</B></Text>
              {{! prettier-ignore }}
              {{!-- <Text @fg="#64748b">  <Span @fg={{this.iconColorFor fighter selected}}>{{fighter.icon}}</Span> <Span @fg={{tierColor fighter.sizeTier}}>{{fighter.sizeTier}}</Span></Text> --}}
              <Box @flexDirection="row" @justifyContent="space-between">
                <Text @fg="#64748b" @paddingLeft={{1}}><Span
                    @fg={{this.iconColorFor fighter selected}}
                  >{{fighter.icon}}</Span></Text>
                <Text
                  @fg={{tierColor fighter.sizeTier}}
                >{{fighter.sizeTier}}</Text>
              </Box>
            </Box>
          </SelectList>
        </Box>

        <Box
          @title="Fish Facts"
          @border={{true}}
          @borderStyle="rounded"
          @borderColor={{this.palette.body}}
          @flexGrow={{1}}
          @flexDirection="column"
          @paddingLeft={{1}}
          @paddingRight={{1}}
        >
          <Box
            @flexDirection="row"
            @justifyContent="space-between"
            @flexShrink={{0}}
          >
            {{! prettier-ignore }}
            <Text @fg={{this.palette.body}}><B>{{upper this.fighter.name}}</B>  <Span @fg="#0f172a" @bg={{tierColor this.fighter.sizeTier}}> {{upper this.fighter.sizeTier}} </Span></Text>
          </Box>
          <Text @fg="#94a3b8" @flexShrink={{0}}><I
            >{{this.fighter.title}}</I></Text>

          <FishStage
            @Species={{this.fighter.Species}}
            @palette={{this.palette}}
            @style={{hash flexGrow=1 minHeight=9 marginBottom=1}}
          />

          <Box @flexDirection="row" @flexShrink={{0}} @gap={{3}}>
            <Box @flexDirection="column" @flexShrink={{0}}>
              {{#each this.fighter.stats as |stat|}}
                <StatBar
                  @label={{stat.label}}
                  @rating={{stat.rating}}
                  @detail={{unless this.isCompact stat.detail}}
                  @color={{this.palette.body}}
                />
              {{/each}}
            </Box>
            <Box @flexDirection="column" @flexGrow={{1}} @flexShrink={{1}}>
              {{! prettier-ignore }}
              <Text @fg="#cbd5e1"><Span @fg="#64748b">SPECIAL  </Span><B><Span @fg={{this.palette.accent}}>{{this.fighter.special.name}}</Span></B></Text>
              <Text @fg="#94a3b8">{{this.fighter.special.description}}</Text>
              {{! prettier-ignore }}
              <Text @fg="#cbd5e1"><Span @fg="#64748b">HABITAT  </Span>{{this.fighter.habitat}}</Text>
              {{! prettier-ignore }}
              <Text @fg="#cbd5e1"><Span @fg="#64748b">MOOD     </Span>{{this.fighter.temperament}}</Text>
              {{! prettier-ignore }}
              <Text @fg="#cbd5e1"><Span @fg="#64748b">MIN TANK </Span>{{this.fighter.unlocksAt}}</Text>
              {{! prettier-ignore }}
              <Text @fg="#cbd5e1"><Span @fg="#64748b">COLORS   </Span><Span @fg="#64748b">◀ </Span><Span @fg={{this.palette.body}}>{{this.paletteName}}</Span><Span @fg="#64748b"> ▶ {{this.paletteNumber}}/{{this.palettes.length}}</Span></Text>
            </Box>
          </Box>
        </Box>
      </Box>

      {{! prettier-ignore }}
      <Text @fg="#64748b" @flexShrink={{0}} @paddingLeft={{1}}><Span @fg="#94a3b8">↑↓/jk</Span> choose · <Span @fg="#94a3b8">←→/hl</Span> colors · <Span @fg="#94a3b8">click</Span> poke the fish</Text>
    </Box>
    <DebugOverlay />
  </template>
}
