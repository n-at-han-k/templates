{
  description = "mruby";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
  };

  outputs = { self, nixpkgs, flake-utils }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs { inherit system; };

        mruby = pkgs.stdenv.mkDerivation {
          pname = "mruby";
          version = "unstable";
          src = pkgs.fetchFromGitHub {
            owner = "mruby";
            repo = "mruby";
            rev = "6973b22885b1d76868832d4a1c83fca5304af3b6";
            hash = "sha256-6CE+4VITd3zd7bQHGgLuc+3zKEyXC+a+q9JFYHnV5aM=";
            fetchSubmodules = true;
          };

          nativeBuildInputs = with pkgs; [
            ruby
            bison
          ];

          dontConfigure = true;

          # Nix's stdenv sets LD=ld, but mruby's rake build uses $LD as the
          # link command; bare ld links without libc/crt. Use the cc driver.
          buildPhase = ''
            runHook preBuild
            export LD="$CC"
            rake
            runHook postBuild
          '';

          installPhase = ''
            runHook preInstall
            mkdir -p $out/lib $out/include $out/bin
            cp -r include/. $out/include/
            if [ -d build/host/include ]; then
              cp -r build/host/include/. $out/include/
            fi
            cp build/host/lib/*.a $out/lib/
            cp -r build/host/bin/. $out/bin/
            runHook postInstall
          '';
        };
      in
      {
        packages = {
          default = mruby;
          mruby = mruby;
        };

        devShells.default = pkgs.mkShell {
          packages = with pkgs; [
            go
            gopls
            gcc
            pkg-config
            ruby
            mruby
          ];

          shellHook = ''
            export MRUBY_ROOT="${mruby}"
            export CGO_CFLAGS="-I${mruby}/include"
            export CGO_LDFLAGS="-L${mruby}/lib -lmruby -lm"
            echo "Loaded Go $(go version | awk '{print $3}') + mruby at $MRUBY_ROOT"
          '';
        };
      }
    );
}
