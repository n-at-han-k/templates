# pnpm-minimal

A minimal TypeScript library scaffolded with [pnpm](https://pnpm.io/) and a
[Nix flake](https://nixos.org/manual/nix/stable/flakes.html). Dual ESM + CJS
output (via [tsup](https://tsup.dev/)) with type declarations.

## Usage

```ts
import { greet } from "pnpm-minimal";

console.log(greet("nathan")); // "hello, nathan"
```

## Develop

With Nix (provides Node 24 + pnpm 12, matching the `packageManager` pin):

```sh
nix develop          # or: direnv allow, if you use direnv
pnpm install
pnpm run dev         # tsup --watch
pnpm run build       # -> dist/{index.js,index.cjs,index.d.ts}
pnpm run typecheck
pnpm test
```

Without Nix, you just need Node >= 20 and pnpm >= 11
(`corepack enable` will honour the `packageManager` pin in `package.json`;
keep that pin in sync with the `pnpm` provided by `flake.nix`/`flake.lock`).

## Nix

```sh
nix build            # builds the package (offline, from pnpm-lock.yaml)
nix flake check      # builds + runs the import/smoke check
nix fmt -- flake.nix # format flake.nix
```

After changing dependencies (`pnpm add`, `pnpm update`, …) the
`pnpmDeps.hash` in `flake.nix` must be regenerated: set it to `""`, run
`nix build`, and copy the `got: sha256-…` value from the error back in.

## Layout

```
src/index.ts        library entry point
src/index.test.ts   vitest tests
tsup.config.ts      ESM/CJS + dts build config
flake.nix           devShell + package (fetchPnpmDeps + pnpmConfigHook)
package.json        exports: "." -> dist/index.{d.ts,js,cjs}
```
