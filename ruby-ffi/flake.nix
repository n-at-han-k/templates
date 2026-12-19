{
  description = "ruby-minimal";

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

          ffiPack = (import ./ffi.nix).${pkgs.stdenv.hostPlatform.system};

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
        };
    };
}
