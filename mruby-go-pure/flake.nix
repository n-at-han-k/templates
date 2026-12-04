{
  description = "mruby-go-pure";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs { inherit system; };
      in
      {
        devShells.default = pkgs.mkShell {
          packages = with pkgs; [
            go
            gopls
          ];

          # The mruby interpreter arrives as generated Go source in the
          # go-mruby-pure module, so there is no C toolchain, no library to
          # link, and nothing for cgo to do.
          shellHook = ''
            export CGO_ENABLED=0
            echo "Loaded Go $(go version | awk '{print $3}') (cgo disabled, pure-Go mruby)"
          '';
        };
      }
    );
}
