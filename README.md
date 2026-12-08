# tui-demo

TypeScript terminal UI app using a local build of `opentui-ember` on Node.js 26+.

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
pnpm demo qr-fun
pnpm demo spinner-fun
```

Use `Ctrl-C` anytime to exit.


## Local development

### Pulling local changes from `opentui-ember`

`opentui-ember` is installed as an injected `file:` dependency so it shares a single `ember-source` instance with this app. After modifying `opentui-ember`:

1. Rebuild `opentui-ember` (`bun run build` in `../../open-source/opentui-ember`).
2. Sync the updated `dist/` into this app:

```bash
pnpm install
```
