{
  description = "C Template";

  inputs = {
    flake-parts.url = "github:hercules-ci/flake-parts";
    git-hooks-nix.url = "github:cachix/git-hooks.nix";
    git-hooks-nix.inputs.nixpkgs.follows = "nixpkgs";
    nixpkgs.url = "nixpkgs";
    systems.url = "github:nix-systems/x86_64-linux";
  };

  outputs =
    inputs@{ flake-parts, ... }:
    # For more information about the C/C++ infrastructure in nixpkgs: https://wiki.nixos.org/wiki/C
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [ inputs.git-hooks-nix.flakeModule ];
      systems = import inputs.systems;
      perSystem =
        { config, pkgs, ... }:
        let
          hooks = config.pre-commit.settings;
          pname = "hello-world"; # package name
          version = "0.0.1";
          src = ./.;
          buildInputs = with pkgs; [
            # add library dependencies here i.e.
            # zlib
            # Tip: you can use `nix-locate foo.h` to find the package that provides a header file, see https://github.com/nix-community/nix-index
          ];
          nativeBuildInputs = with pkgs; [
            # add build dependencies here
            ## For mesonbuild:
            # meson ninja
            ## For cmake:
            # cmake
            ## For autotools:
            # autoconf-archive
            # autoreconfHook
            pkg-config
            # clangd language server.
            # Also start your IDE/editor from the shell provided by `nix develop` as the wrapped clangd from clang-tools needs environment variables set by the shell
            # clang-tools
          ];
        in
        {
          pre-commit = {
            check.enable = true;
            settings.hooks.nixfmt.enable = true;
          };

          devShells.default = pkgs.mkShell {
            inherit buildInputs nativeBuildInputs;
            packages = hooks.enabledPackages;
            shellHook = ''
              ln -sfn ${hooks.configFile} .pre-commit-config.yaml
              ${hooks.package}/bin/prek install \
                --git-dir "$(git rev-parse --path-format=absolute --git-common-dir)" \
                -c .pre-commit-config.yaml -t pre-commit >/dev/null
            '';

            # You can use NIX_CFLAGS_COMPILE to set the default CFLAGS for the shell
            # NIX_CFLAGS_COMPILE = "-g";
            # You can use NIX_LDFLAGS to set the default linker flags for the shell
            # NIX_LDFLAGS = "-L${lib.getLib zstd}/lib -lzstd";
          };

          # Pinned gcc: remain on gcc10 even after `nix flake update`
          # default = pkgs.mkShell.override { stdenv = pkgs.gcc10Stdenv; } {
          #   inherit buildInputs nativeBuildInputs;
          # };

          # Clang example:
          # default = pkgs.mkShell.override { stdenv = pkgs.clangStdenv; } {
          #   inherit buildInputs nativeBuildInputs;
          # };

          packages.default = pkgs.stdenv.mkDerivation {
            inherit
              buildInputs
              nativeBuildInputs
              pname
              version
              src
              ;
          };
        };
    };
}
