{
  description = "pnpm-minimal — a minimal TypeScript library (pnpm + Nix flake)";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    { self, nixpkgs }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      forAllSystems = nixpkgs.lib.genAttrs systems;
    in
    {
      packages = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          # Keep in sync with package.json ("name"/"version").
          pname = "pnpm-minimal";
          version = "0.1.0";
          src = pkgs.lib.cleanSource ./.;
        in
        {
          default = pkgs.stdenv.mkDerivation (finalAttrs: {
            inherit pname version src;

            # Prefetched pnpm store so `nix build` works offline/sandboxed.
            # Regenerate after dependency changes: set hash = "" (or the
            # fakeHash below), run `nix build`, copy the `got: sha256-…`
            # value from the mismatch error back in.
            pnpmDeps = pkgs.fetchPnpmDeps {
              inherit pname version src;
              pnpm = pkgs.pnpm;
              fetcherVersion = 4;
              hash = "sha256-8zfnl7v/xVS1kIXoZ1wRfSezMWAXmLy14cm375HxWyo=";
            };

            nativeBuildInputs = with pkgs; [
              nodejs_24
              pnpm
              pnpmConfigHook
            ];

            buildPhase = ''
              runHook preBuild
              pnpm run build
              runHook postBuild
            '';

            installPhase = ''
              runHook preInstall
              mkdir -p $out
              cp -r dist $out/dist
              cp package.json README.md LICENSE $out/
              runHook postInstall
            '';

            meta = with pkgs.lib; {
              description = "A minimal TypeScript library scaffolded with pnpm and a Nix flake";
              license = licenses.mit;
              platforms = platforms.unix;
            };
          });
        }
      );

      checks = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          pkg = self.packages.${system}.default;
        in
        {
          # Smoke check: the built ESM and CJS entry points load and work.
          smoke = pkgs.runCommand "pnpm-minimal-smoke" { } ''
            ${pkgs.nodejs_24}/bin/node -e '
              const fs = require("fs");
              if (!fs.existsSync("${pkg}/dist/index.js")) throw new Error("missing ESM dist/index.js");
              if (!fs.existsSync("${pkg}/dist/index.cjs")) throw new Error("missing CJS dist/index.cjs");
              if (!fs.existsSync("${pkg}/dist/index.d.ts")) throw new Error("missing dist/index.d.ts");
            '
            ${pkgs.nodejs_24}/bin/node --input-type=module -e '
              import { greet } from "${pkg}/dist/index.js";
              if (greet("nix") !== "hello, nix") throw new Error("ESM greet() mismatch");
            '
            ${pkgs.nodejs_24}/bin/node -e '
              const { greet } = require("${pkg}/dist/index.cjs");
              if (greet("nix") !== "hello, nix") throw new Error("CJS greet() mismatch");
            '
            touch $out
          '';
        }
      );

      devShells = forAllSystems (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
        in
        {
          default = pkgs.mkShell {
            packages = with pkgs; [
              nodejs_24
              pnpm
              git
            ];

            shellHook = ''
              echo "pnpm-minimal dev shell: $(node --version), pnpm $(pnpm --version)"
            '';
          };
        }
      );

      formatter = forAllSystems (system: nixpkgs.legacyPackages.${system}.nixfmt);
    };
}
