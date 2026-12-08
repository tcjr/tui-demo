import { render } from 'opentui-ember';
import DemoDashboard, { DEMOS } from './demo-dashboard.gts';

const [demoArg] = process.argv.slice(2);

if (!demoArg) {
  await render(DemoDashboard);
} else {
  const id = demoArg.replace(/\.gts$/, '');
  const demo = DEMOS.find((entry) => entry.id === id);

  if (!demo) {
    const available = DEMOS.map((entry) => entry.id).join(', ');
    console.error(`Unknown demo "${demoArg}". Available demos: ${available}`);
    process.exit(1);
  }

  await render(demo.component);
}
