{
  description = "A report built with Pandoc, XeLaTex and a custom font";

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
      systems = [ "x86_64-linux" ];
      perSystem =
        { config, pkgs, ... }:
        let
          hooks = config.pre-commit.settings;
          fonts = pkgs.makeFontsConf { fontDirectories = [ pkgs.dejavu_fonts ]; };
        in
        {
          pre-commit = {
            check.enable = true;
            settings.hooks.nixfmt.enable = true;
          };
          packages.report = pkgs.stdenv.mkDerivation {
            name = "XelatexReport";
            src = ./.;
            buildInputs = with pkgs; [
              pandoc
              haskellPackages.pandoc-crossref
              texlive.combined.scheme-small
            ];
            phases = [
              "unpackPhase"
              "buildPhase"
            ];
            buildPhase = ''
              export FONTCONFIG_FILE=${fonts}
              mkdir -p $out
              pandoc README.md --filter pandoc-crossref --citeproc --pdf-engine=xelatex -o $out/README.pdf
            '';
          };
          packages.default = config.packages.report;
          devShells.default = pkgs.mkShell {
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
