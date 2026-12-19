{
  inputs = {
    flake-parts.url = "github:hercules-ci/flake-parts";
    git-hooks-nix.url = "github:cachix/git-hooks.nix";
    git-hooks-nix.inputs.nixpkgs.follows = "nixpkgs";
    poetry2nix.url = "github:nix-community/poetry2nix";
    # Follow poetry2nix's own tested nixpkgs, rather than an independently
    # floating one, to avoid nixpkgs.lib.licenses changes poetry2nix hasn't
    # caught up with yet (e.g. composite license combinators as functions).
    nixpkgs.follows = "poetry2nix/nixpkgs";
  };

  outputs =
    inputs@{ self, flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ inputs.git-hooks-nix.flakeModule ];
      systems = [
        "x86_64-linux"
        "x86_64-darwin"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      perSystem =
        { config, pkgs, ... }:
        let
          hooks = config.pre-commit.settings;
          inherit (inputs.poetry2nix.lib.mkPoetry2Nix { inherit pkgs; })
            mkPoetryApplication
            mkPoetryEnv
            ;
        in
        {
          pre-commit = {
            check.enable = true;
            settings.hooks.nixfmt.enable = true;
          };
          packages.default = mkPoetryApplication { projectDir = self; };
          devShells.default = pkgs.mkShellNoCC {
            packages = [
              (mkPoetryEnv { projectDir = self; })
              pkgs.poetry
            ]
            ++ hooks.enabledPackages;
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
