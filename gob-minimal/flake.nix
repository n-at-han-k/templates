{
  description = "cloudfs";

  inputs = {
    flake-parts.url = "github:hercules-ci/flake-parts";
    git-hooks-nix.url = "github:cachix/git-hooks.nix";
    git-hooks-nix.inputs.nixpkgs.follows = "nixpkgs";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    inputs@{ flake-parts, ... }:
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
          gemset = import ./gemset.nix;

          ffiPack =
            {
              x86_64-linux = {
                platform = "x86_64-linux-gnu";
                sha256 = "0bbmph141hwnn3m4k8hx8nhy1imfjpz87h595ww4n1xf5r6b2gcx";
              };
              aarch64-linux = {
                platform = "aarch64-linux-gnu";
                sha256 = "1pw0q28nvllqysx7g9gv6vy2gz6csbiwm8rx37hzbn7zj5pz025j";
              };
              aarch64-darwin = {
                platform = "arm64-darwin";
                sha256 = "06q06ylk32yma4ms84sd6cxhlcvp1sbbyal58q51n98r2jpil1qr";
              };
              x86_64-darwin = {
                platform = "x86_64-darwin";
                sha256 = "15m4rlngxc2ff6pb4b1a11fbvkxl16vn4jgndh4kacng4c2kjw5a";
              };
            }
            .${pkgs.stdenv.hostPlatform.system};

          gobPack = (import ./gob-lang.nix).${pkgs.stdenv.hostPlatform.system};

          gems = pkgs.bundlerEnv {
            name = "default-gems";
            ruby = pkgs.ruby_4_0;
            gemfile = ./Gemfile;
            lockfile = ./Gemfile.lock;
            groups = [
              "default"
              "development"
            ];
            gemset = pkgs.lib.recursiveUpdate gemset {
              ffi.platform = ffiPack.platform;
              ffi.source.sha256 = ffiPack.sha256;

              gob-lang.platform = gobPack.platform;
              gob-lang.source.sha256 = gobPack.sha256;
            };
          };
        in
        {
          pre-commit = {
            check.enable = true;
            settings.hooks.nixfmt.enable = true;
          };

          devShells.default = pkgs.mkShell {
            nativeBuildInputs = with pkgs; [
              pkg-config
            ];

            buildInputs = with pkgs; [
              bundix
              gems
              gems.wrappedRuby

              go_1_27
              gopls
              gotools
            ];

            packages = hooks.enabledPackages;

            shellHook = ''
              ln -sfn ${hooks.configFile} .pre-commit-config.yaml
              ${hooks.package}/bin/prek install \
                --git-dir "$(git rev-parse --path-format=absolute --git-common-dir)" \
                -c .pre-commit-config.yaml -t pre-commit >/dev/null
              export GEM_PATH="${gems}/${pkgs.ruby_4_0.gemPath}"''${GEM_PATH:+:$GEM_PATH}
              export BUNDLE_FORCE_RUBY_PLATFORM=false
              export BUNDLE_GEMFILE="$PWD/Gemfile"
              export BUNDLE_FROZEN=false
              export PATH="$PWD/build:$PWD/bin:$PWD/hack:$PATH"

              if [ -n "''${ZSH_VERSION:-}" ]; then
                alias rake='noglob rake'
              fi
            '';
          };

          devShells.ci = pkgs.mkShell {
            nativeBuildInputs = with pkgs; [
              pkg-config
            ];

            buildInputs = with pkgs; [
              bundix
              gems
              gems.wrappedRuby

              go_1_27
            ];

            packages = hooks.enabledPackages;

            shellHook = ''
              ln -sfn ${hooks.configFile} .pre-commit-config.yaml
              ${hooks.package}/bin/prek install \
                --git-dir "$(git rev-parse --path-format=absolute --git-common-dir)" \
                -c .pre-commit-config.yaml -t pre-commit >/dev/null
              export GEM_PATH="${gems}/${pkgs.ruby_4_0.gemPath}"''${GEM_PATH:+:$GEM_PATH}
              export BUNDLE_FORCE_RUBY_PLATFORM=false
              export BUNDLE_GEMFILE="$PWD/Gemfile"
              export BUNDLE_FROZEN=false
              export PATH="$PWD/build:$PWD/bin:$PWD/hack:$PATH"
            '';
          };
        };
    };
}
