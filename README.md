# tui-demo

TypeScript terminal UI app using [`opentui-ember`](https://www.npmjs.com/package/opentui-ember) on Node.js 26+.

## Scripts

```bash
pnpm start        # Open the interactive demo dashboard with Node.js 26+
pnpm demo [name]  # Launch a single demo directly
pnpm typecheck    # Type-check .gts templates and TS with Glint (ember-tsc)
pnpm test         # Run headless UI tests with node:test
pnpm test:ui      # Run tests in a custom TUI runner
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
