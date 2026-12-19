{
  description = "Python environment using micromamba";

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
          python-env = pkgs.buildFHSUserEnv {
            name = "python-env";
            targetPkgs =
              pkgs:
              with pkgs; [
                micromamba
                just
              ];
            profile = ''
              export PATH=${pkgs.vscodium.fhs}/bin:$PATH
              export MAMBA_ROOT_PREFIX=./.mamba

              eval "$(micromamba shell hook -s bash)"

              if [ ! -d $MAMBA_ROOT_PREFIX ]; then
                micromamba create -f env.yml
              fi
              micromamba activate python-env
            '';
          };
        in
        {
          pre-commit = {
            check.enable = true;
            settings.hooks.nixfmt.enable = true;
          };
          devShells.default = pkgs.mkShell {
            buildInputs = [
              python-env
            ];
            packages = hooks.enabledPackages;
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
