import Component from '@glimmer/component';
import { Text, createRenderableComponent } from 'opentui-ember';
import { QRCodeRenderable } from '@opentui/qrcode';

// This is how you make a renderable into a component
const QRCode = createRenderableComponent(QRCodeRenderable);

export default class QRDemo extends Component {
  url = 'https://emberjs.com';

  <template>
    <QRCode @content={{this.url}} @quietZone={{4}} @scale={{1}} />
    <Text>{{this.url}}</Text>
  </template>
}
