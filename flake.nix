{
  description = "templates";

  inputs = {
    flake-parts.url = "github:hercules-ci/flake-parts";
    git-hooks-nix.url = "github:cachix/git-hooks.nix";
    git-hooks-nix.inputs.nixpkgs.follows = "nixpkgs";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    inputs@{ flake-parts, ... }:
    let
      dirs = builtins.filter (name: (builtins.readDir ./.).${name} == "directory") (
        builtins.attrNames (builtins.readDir ./.)
      );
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
        in
        {
          pre-commit = {
            check.enable = true;
            settings.hooks.nixfmt.enable = true;
          };
          devShells.default = pkgs.mkShell {
            shellHook = ''
              ln -sfn ${hooks.configFile} .pre-commit-config.yaml
              ${hooks.package}/bin/prek install \
                --git-dir "$(git rev-parse --path-format=absolute --git-common-dir)" \
                -c .pre-commit-config.yaml -t pre-commit >/dev/null
            '';
            packages = hooks.enabledPackages;
          };
        };
      flake = {
        templates = builtins.listToAttrs (
          map (name: {
            inherit name;
            value = {
              path = ./. + "/${name}";
              description = (import (./. + "/${name}/flake.nix")).description;
            };
          }) dirs
        );
      };
    };
}
