{
  description = "A very basic flake";

  inputs = {
    flake-parts.url = "github:hercules-ci/flake-parts";
    git-hooks-nix.url = "github:cachix/git-hooks.nix";
    git-hooks-nix.inputs.nixpkgs.follows = "nixpkgs";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    inputs@{ self, flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ inputs.git-hooks-nix.flakeModule ];
      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      perSystem =
        { config, pkgs, self', ... }:
        let
          hooks = config.pre-commit.settings;
        in
        {
          pre-commit = {
            check.enable = true;
            settings.hooks.nixfmt.enable = true;
          };

          # Executed by `nix build .#hello`
          packages.hello = pkgs.hello;
          # Executed by `nix build`
          packages.default = self'.packages.hello;

          # Executed by `nix run .#hello`
          apps.hello = {
            type = "app";
            program = "${self'.packages.hello}/bin/hello";
          };
          # Executed by `nix run`
          apps.default = self'.apps.hello;

          # Used by `nix develop .#hello`
          devShells.hello = pkgs.mkShell {
            buildInputs = with pkgs; [ ];
            packages = hooks.enabledPackages;
            LD_LIBRARY_PATH = pkgs.lib.makeLibraryPath (with pkgs; [ ]);
            shellHook = ''
              ln -sfn ${hooks.configFile} .pre-commit-config.yaml
              ${hooks.package}/bin/prek install \
                --git-dir "$(git rev-parse --path-format=absolute --git-common-dir)" \
                -c .pre-commit-config.yaml -t pre-commit >/dev/null
            '';
          };
          # Used by `nix develop`
          devShells.default = self'.devShells.hello;
        };
      flake = {
        overlays.hello = final: prev: {
          hello = self.packages."${prev.system}".hello;
        };
        overlays.default = self.overlays.hello;
      };
    };
}
