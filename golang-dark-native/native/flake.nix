{
  description = "Expo web build for the native app";

  inputs = {
    flake-parts.url = "github:hercules-ci/flake-parts";
    git-hooks-nix.url = "github:cachix/git-hooks.nix";
    git-hooks-nix.inputs.nixpkgs.follows = "nixpkgs";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    inputs@{ flake-parts, ... }:
    let
      nodeVersion = 24;
    in
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ inputs.git-hooks-nix.flakeModule ];
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      perSystem =
        { config, pkgs, ... }:
        let
          hooks = config.pre-commit.settings;
          nodejs = pkgs."nodejs_${toString nodeVersion}";
          web = pkgs.buildNpmPackage {
            pname = "native-web";
            version = "1.0.0";
            src = ./.;

            inherit nodejs;

            npmDeps = pkgs.importNpmLock { npmRoot = ./.; };
            npmConfigHook = pkgs.importNpmLock.npmConfigHook;

            # The web bundle is pure JavaScript; nothing needs a native rebuild.
            npmRebuild = false;

            env = {
              CI = "1";
              EXPO_NO_TELEMETRY = "1";
              EXPO_OFFLINE = "1";
            };

            buildPhase = ''
              runHook preBuild

              export HOME="$TMPDIR"
              npx expo export --platform web --output-dir dist

              runHook postBuild
            '';

            installPhase = ''
              runHook preInstall

              mkdir -p "$out"
              cp -r dist/. "$out/"

              runHook postInstall
            '';
          };
        in
        {
          pre-commit = {
            check.enable = true;
            settings.hooks.nixfmt.enable = true;
          };
          packages = {
            inherit web;
            default = web;
          };
          devShells.default = pkgs.mkShellNoCC {
            packages = [ nodejs ] ++ hooks.enabledPackages;
            shellHook = ''
              ln -sfn ${hooks.configFile} .pre-commit-config.yaml
              ${hooks.package}/bin/prek install \
                --git-dir "$(git rev-parse --path-format=absolute --git-common-dir)" \
                -c .pre-commit-config.yaml -t pre-commit >/dev/null
            '';
          };
        };
    };
}
