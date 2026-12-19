{
  description = "OCaml Template";

  inputs = {
    flake-parts.url = "github:hercules-ci/flake-parts";
    git-hooks-nix.url = "github:cachix/git-hooks.nix";
    git-hooks-nix.inputs.nixpkgs.follows = "nixpkgs";
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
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
          ocamlPackages = pkgs.ocamlPackages;

          buildInputs = [
            # Add library dependencies here
          ];

          nativeBuildInputs = with pkgs; [
            ocamlPackages.ocaml
            # the dune build system
            ocamlPackages.dune_3

            # If you're on NixOS, you'll probably want this (See: https://wiki.nixos.org/wiki/OCaml#Manual_build_with_ocamlc,_findlib,_ocamlfind)
            # ocamlPackages.findlib

            # Additionally, add any development packages you want
            # A fancy REPL...
            # ocamlPackages.utop
            # Editor integration...
            # ocamlPackages.merlin
            # ocamlPackages.lsp
            # Formatting...
            # ocamlPackages.ocamlformat
            # ocamlPackages.ocp-indent
          ];
        in
        {
          pre-commit = {
            check.enable = true;
            settings.hooks.nixfmt.enable = true;
          };
          packages.default = ocamlPackages.buildDunePackage {
            pname = "template";
            version = "0.0.0";
            duneVersion = "3";
            src = ./.;

            strictDeps = true;

            inherit nativeBuildInputs buildInputs;
          };

          devShells.default = pkgs.mkShell {
            inherit nativeBuildInputs buildInputs;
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
