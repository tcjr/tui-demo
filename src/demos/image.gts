import type Owner from '@ember/owner';
import Component from '@glimmer/component';
import { tracked } from '@glimmer/tracking';
import {
  resolveImageRenderProtocol,
  type BorderSides,
  type ImageFit,
  type ImageInfo,
  type ImageRenderProtocol,
  type KeyEvent,
  type NativeImage,
} from '@opentui/core';
import {
  B,
  Box,
  Image,
  Span,
  Text,
  on,
  useKeyboard,
  useRenderer,
} from 'opentui-ember';

const HEADER_BORDER: BorderSides[] = ['bottom'];

export interface ImageSample {
  name: string;
  filename: string;
  source: URL;
}

export const IMAGE_SAMPLES: readonly ImageSample[] = [
  {
    name: 'Campfire',
    filename: 'campfire.png',
    source: new URL('../assets/campfire.png', import.meta.url),
  },
  {
    name: 'Mountain Sunset',
    filename: 'sunset.jpg',
    source: new URL('../assets/sunset.jpg', import.meta.url),
  },
];

export const IMAGE_FITS: readonly ImageFit[] = ['fit', 'cover', 'fill'];

export const IMAGE_PROTOCOLS: readonly ImageRenderProtocol[] = [
  'auto',
  'kitty',
  'sixel',
  'blocks',
];

export default class ImageDemo extends Component {
  @tracked sampleIndex = 0;
  @tracked fitIndex = 0;
  @tracked protocolIndex = 0;
  @tracked imageInfo: ImageInfo | null = null;
  @tracked loadError: string | null = null;

  renderer = useRenderer(this);

  constructor(owner: Owner, args: object) {
    super(owner, args);
    useKeyboard(this, this.handleKey);
  }

  get sample(): ImageSample {
    return IMAGE_SAMPLES[this.sampleIndex] ?? IMAGE_SAMPLES[0]!;
  }

  get fit(): ImageFit {
    return IMAGE_FITS[this.fitIndex] ?? 'fit';
  }

  get protocol(): ImageRenderProtocol {
    return IMAGE_PROTOCOLS[this.protocolIndex] ?? 'auto';
  }

  get effectiveProtocol(): Exclude<ImageRenderProtocol, 'auto'> {
    return resolveImageRenderProtocol(
      this.protocol,
      this.renderer.capabilities,
      this.renderer.resolution !== null,
    );
  }

  get protocolLabel(): string {
    return this.protocol === 'auto'
      ? `auto (${this.effectiveProtocol})`
      : this.protocol;
  }

  get statusText(): string {
    if (this.loadError) return `Error: ${this.loadError}`;
    if (this.imageInfo) {
      return `${this.imageInfo.format.toUpperCase()} · ${this.imageInfo.width}×${this.imageInfo.height}`;
    }
    return 'Loading…';
  }

  handleLoad = (image: NativeImage) => {
    this.imageInfo = image.info();
    this.loadError = null;
  };

  handleError = (error: unknown) => {
    this.imageInfo = null;
    this.loadError = error instanceof Error ? error.message : String(error);
  };

  handleKey = (key: KeyEvent) => {
    if (key.ctrl || key.meta) return;

    if (
      key.name === 'right' ||
      key.name === 'l' ||
      key.name === 'tab' ||
      key.name === 'space'
    ) {
      this.sampleIndex = (this.sampleIndex + 1) % IMAGE_SAMPLES.length;
      this.imageInfo = null;
      this.loadError = null;
    } else if (key.name === 'left' || key.name === 'h') {
      this.sampleIndex =
        (this.sampleIndex - 1 + IMAGE_SAMPLES.length) % IMAGE_SAMPLES.length;
      this.imageInfo = null;
      this.loadError = null;
    } else if (key.name === 'f') {
      this.fitIndex = (this.fitIndex + 1) % IMAGE_FITS.length;
    } else if (key.name === 'p') {
      this.protocolIndex = (this.protocolIndex + 1) % IMAGE_PROTOCOLS.length;
    }
  };

  <template>
    <Box @flexDirection="column" @width="100%" @height="100%">
      <Box
        @backgroundColor="#1e293b"
        @border={{HEADER_BORDER}}
        @borderColor="#64748b"
        @flexDirection="column"
        @flexShrink={{0}}
        @paddingX={{1}}
      >
        <Text>
          <B>Image</B>
          <Span @fg="#94a3b8">
            ·
            {{this.sample.name}}
            ({{this.sample.filename}}) ·
            {{this.statusText}}
          </Span>
        </Text>
        <Text @fg="#94a3b8">
          <Span @fg="#38bdf8">←→/hl</Span>
          image ·
          <Span @fg="#38bdf8">f</Span>
          fit ({{this.fit}}) ·
          <Span @fg="#38bdf8">p</Span>
          protocol ({{this.protocolLabel}})
        </Text>
      </Box>

      <Box @flexGrow={{1}} @flexShrink={{1}} @minHeight={{0}} @padding={{1}}>
        <Box
          @border={{true}}
          @borderStyle="rounded"
          @borderColor="#475569"
          @title={{this.sample.filename}}
          @width="100%"
          @height="100%"
        >
          <Image
            @source={{this.sample.source}}
            @fit={{this.fit}}
            @protocol={{this.protocol}}
            @width="100%"
            @height="100%"
            {{on "load" this.handleLoad}}
            {{on "error" this.handleError}}
          />
        </Box>
      </Box>
    </Box>
  </template>
}
