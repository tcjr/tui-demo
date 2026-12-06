# tui-demo

TypeScript + pnpm terminal UI app using a local build of `opentui-ember` on Node.js 26+ (no Bun required).

## Scripts

```bash
pnpm start      # Run the TUI app with Node.js 26+
pnpm typecheck  # Type-check .gts templates and TS with Glint (ember-tsc)
pnpm test       # Run headless UI tests with node:test
```

## Pulling local changes from `opentui-ember`

`opentui-ember` is installed as an injected `file:` dependency so it shares a single `ember-source` instance with this app. After modifying `opentui-ember`:

1. Rebuild `opentui-ember` (`bun run build` in `../../open-source/opentui-ember`).
2. Sync the updated `dist/` into this app:

```bash
pnpm install
```
