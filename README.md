# tui-demo

TypeScript terminal UI app using [`opentui-ember`](https://www.npmjs.com/package/opentui-ember) on Node.js 26+.

## Quick start

Run it without cloning (requires Node.js 26.4+):

```bash
npx @tcjr/tui-demo            # or: pnpm dlx @tcjr/tui-demo
npx @tcjr/tui-demo counter    # jump straight to a single demo
```

Available demos: `color-picker`, `counter`, `gradient`, `minesweeper`, `pomodoro`, `qr`, `spinner`, `split-pane`.

## Scripts

```bash
pnpm start        # Open the interactive demo dashboard with Node.js 26+
pnpm demo [name]  # Launch a single demo directly
pnpm typecheck    # Type-check .gts templates and TS with Glint (ember-tsc)
pnpm test         # Run headless UI tests with node:test
pnpm test:ui      # Run tests in a custom TUI runner
pnpm build        # Precompile src/ to dist/ (runs automatically on pack/publish)
```

## Running the demo dashboard

Running `pnpm start` opens the interactive dashboard. Use `Ctrl-X` inside a demo to return to the menu, or `Ctrl-C` anytime to exit.

## Running an individual demo

Pass a demo name to `pnpm demo` to launch it directly without the dashboard:

```bash
pnpm demo counter
pnpm demo qr
```

Use `Ctrl-C` anytime to exit.

## Local development

### Testing local changes to `opentui-ember`

To try unpublished changes, build `opentui-ember` (`bun run build` in `../../open-source/opentui-ember`) and link it:

```bash
pnpm link ../../open-source/opentui-ember
```

Run `pnpm install` to go back to the published package.

### Packaging and publishing

When the app is installed from npm, its source sits under `node_modules`, and `opentui-ember`'s loader doesn't compile files there. So `scripts/build.js` precompiles `src/**/*.gts` to plain JS in `dist/`, and `bin/tui-demo.js` runs `dist/index.js` with the Node flags the app needs. The `prepack` script runs the build, so `dist/` is always fresh when you pack or publish. `dist/` is git-ignored.

To try the packaged CLI without publishing:

```bash
pnpm pack
npx ./tcjr-tui-demo-0.0.1.tgz
pnpm dlx file:$PWD/tcjr-tui-demo-0.0.1.tgz   # pnpm dlx needs an absolute path
```

To publish, run `npm publish`. It publishes publicly, because `publishConfig.access` is set to `public`.
