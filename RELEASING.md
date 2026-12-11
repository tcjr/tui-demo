# Releasing

How to publish a new version of `@tcjr/tui-demo` to npm.

Changes reach `main` through pull requests, so the version bump goes through a PR too. The tag and the publish happen on `main` after it merges.

## 1. Check your setup

```bash
npm whoami   # must print an account with publish rights to the @tcjr scope
node -v      # must satisfy "engines" in package.json (>= 26.4.0)
```

If `npm whoami` fails, run `npm login`.

## 2. Start from a clean, current `main`

```bash
git switch main
git pull
git status   # must be clean
pnpm install
```

Make sure `opentui-ember` isn't linked to a local checkout. `pnpm link` writes an `overrides` entry into `pnpm-workspace.yaml` (and the lockfile). Remove it and run `pnpm install` again, so the release uses the published package.

## 3. Run the checks

```bash
pnpm lint:format
pnpm typecheck
pnpm test
```

Fix anything that fails before you go on.

## 4. Pick the version

Follow [semver](https://semver.org/). While the package is `0.x`:

- **patch** (`0.0.1` → `0.0.2`): fixes and small tweaks.
- **minor** (`0.0.1` → `0.1.0`): new demos, new CLI arguments, or anything that breaks existing use.

## 5. Bump the version in a pull request

```bash
git switch -c release-vX.Y.Z
npm version <patch|minor|major> --no-git-tag-version
git commit -am "Release vX.Y.Z"
git push -u origin release-vX.Y.Z
gh pr create --fill
```

`--no-git-tag-version` updates `package.json` without making a commit or a tag. The tag comes later, on `main`, so it points at the merged commit.

Merge the PR once it's approved.

## 6. Tag the release on `main`

```bash
git switch main
git pull
git tag vX.Y.Z
git push origin vX.Y.Z
```

## 7. Smoke-test the package

```bash
pnpm pack
npx ./tcjr-tui-demo-X.Y.Z.tgz
npx ./tcjr-tui-demo-X.Y.Z.tgz counter
rm tcjr-tui-demo-X.Y.Z.tgz
```

`pnpm pack` runs `prepack`, which rebuilds `dist/`. Check that the dashboard opens and a single demo starts.

Then check what will go to npm:

```bash
npm publish --dry-run
```

The file list should hold only `bin/`, `dist/`, `package.json` and `README.md`, and the version should be the new one.

## 8. Publish

```bash
npm publish
```

`prepack` rebuilds `dist/` first. `publishConfig.access` is `public`, so you don't need `--access public`. If your account has 2FA, npm asks for a one-time code.

## 9. Verify

```bash
npm view @tcjr/tui-demo version   # should print X.Y.Z
npx @tcjr/tui-demo@X.Y.Z
```

## 10. Create a GitHub release (optional)

```bash
gh release create vX.Y.Z --generate-notes
```

## If something goes wrong

- **Publish failed before upload** (auth, OTP, network): fix the cause and run `npm publish` again. Nothing was published.
- **You published a broken version**: you can't reuse a version number. Fix the problem, release a new patch, and deprecate the bad one:
  ```bash
  npm deprecate @tcjr/tui-demo@X.Y.Z "Broken release, use X.Y.Z+1"
  ```
  `npm unpublish` works only within 72 hours and only when nothing depends on the version. Prefer deprecating.
- **Tag points at the wrong commit** (not yet published): `git tag -d vX.Y.Z && git push origin :refs/tags/vX.Y.Z`, then tag again.
