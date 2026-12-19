{
  description = "A C++ template using cmake for nix";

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
        { config, pkgs, ... }:
        let
          hooks = config.pre-commit.settings;
        in
        {
          pre-commit = {
            check.enable = true;
            settings.hooks.nixfmt.enable = true;
          };

          packages.default = pkgs.stdenv.mkDerivation {
            pname = "template";
            version = "0.1.0";

            src = ./.;

            nativeBuildInputs = with pkgs; [
              cmake
            ];

            buildInputs = [ ];

            cmakeFlags = [ ];

            meta = with pkgs.lib; {
              homepage = "https://github.com/MordragT/nix-templates/tree/master/cpp";
              description = "A C++ template using cmake for nix";
              licencse = licenses.mit;
              platforms = platforms.all;
              maintainers = with maintainers; [ mordrag ];
            };
          };

          devShells.default =
            let
              buildInputs = with pkgs; [
                just
                stdenv.cc.cc
                cmake
              ];
            in
            pkgs.mkShell {
              inherit buildInputs;
              packages = hooks.enabledPackages;
              LD_LIBRARY_PATH = pkgs.lib.makeLibraryPath buildInputs;
              shellHook = ''
                ln -sfn ${hooks.configFile} .pre-commit-config.yaml
                ${hooks.package}/bin/prek install \
                  --git-dir "$(git rev-parse --path-format=absolute --git-common-dir)" \
                  -c .pre-commit-config.yaml -t pre-commit >/dev/null
              '';
            };
        };
      flake = {
        overlays.default = final: prev: {
          hello = self.packages."${prev.system}".hello;
        };
      };
    };
}
