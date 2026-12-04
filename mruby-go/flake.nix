{
  description = "mruby-go";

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

          nativeBuildInputs = with pkgs; [ ruby bison ];

          dontConfigure = true;

          # mruby reads its build description from a Ruby file, and this is the
          # whole of it. prism/mrbgem is the C gem that hands Prism's AST to
          # Ruby; it stays out of `src` so editing it does not refetch mruby.
          #
          # MRC_DEBUG is what keeps Prism's serializer. mruby-compiler
          # otherwise compiles Prism with PRISM_BUILD_MINIMAL, which becomes
          # PRISM_EXCLUDE_SERIALIZATION in prism/excludes.h and drops
          # pm_serialize() -- the entry point Prism's Ruby AST is built from,
          # and so what syntax_tree's parser ultimately stands on.
          #
          # mruby-encoding is here because that deserializer asks strings for
          # #encoding and #force_encoding, which the default gembox omits.
          buildConfig = pkgs.writeText "build_config.rb" ''
            MRuby::Build.new do |conf|
              conf.toolchain
              conf.cc.defines << 'MRC_DEBUG'
              conf.gembox 'default'
              conf.gem core: 'mruby-encoding'
              conf.gem '${./mruby}'
            end
          '';

          # Nix's stdenv sets LD=ld, but mruby's rake build uses $LD as the
          # link command; bare ld links without libc/crt. Use the cc driver.
          buildPhase = /* bash */ ''
            runHook preBuild
            export LD="$CC"
            export MRUBY_CONFIG="$buildConfig"
            rake
            runHook postBuild
          '';

          installPhase = /* bash */ ''
            runHook preInstall
            mkdir -p $out/lib $out/include $out/bin
            cp -r include/. $out/include/
            if [ -d build/host/include ]; then
              cp -r build/host/include/. $out/include/
            fi
            cp build/host/lib/*.a $out/lib/
            cp -r build/host/bin/. $out/bin/

            # Prism's headers, so the gem can call the parser already linked
            # into libmruby.a. mruby does not install these: it treats Prism as
            # private to mruby-compiler. Two roots, because Prism is half
            # generated -- the submodule ships headers, the template step
            # writes ast.h and friends into the build root.
            cp -r mrbgems/mruby-compiler/lib/prism/include/. $out/include/
            if [ -d build/prism/include ]; then
              cp -r build/prism/include/. $out/include/
            fi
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

          shellHook = /* bash */ ''
            export MRUBY_ROOT="${mruby}"
            export CGO_CFLAGS="-I${mruby}/include"
            export CGO_LDFLAGS="-L${mruby}/lib -lmruby -lm"
            echo "Loaded Go $(go version | awk '{print $3}') + mruby (Prism) at $MRUBY_ROOT"
          '';
        };
      }
    );
}
