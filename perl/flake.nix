{
  description = "Perl Template";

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
          perlEnv = pkgs.perl.withPackages (ps: [
            # Add CPAN deps here, e.g.:
            # ps.DBI
            # ps.JSON
            # ps.LWP
          ]);
        in
        {
          pre-commit = {
            check.enable = true;
            settings.hooks.nixfmt.enable = true;
          };

          devShells.default = pkgs.mkShell {
            packages = [
              perlEnv
              pkgs.perlPackages.Appcpanminus # cpanm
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
