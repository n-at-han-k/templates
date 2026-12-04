{
  description = "mruby-go-pure";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";

    # The wasm -> Go translator. Pinned to the revision go-mruby-pure's
    # DEWASM_REVISION names: generated code is only reproducible against the
    # translator that produced it.
    dewasm = {
      url = "github:dewasm/dewasm/c89662a8904df918477d680903141d5086f0e39c";
      flake = false;
    };

    # The sibling template, for its mruby-wasm output: the same interpreter it
    # builds natively, compiled to wasm32-wasi behind go-mruby-pure's guest
    # ABI shim. Translating that is all this flake does.
    mruby-go.url = "path:../mruby-go";
  };

  outputs = { self, nixpkgs, flake-utils, dewasm, mruby-go }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = import nixpkgs { inherit system; };

        # A plain cargo workspace; the binary lives in crates/dewasm.
        dewasmBin = pkgs.rustPlatform.buildRustPackage {
          pname = "dewasm";
          version = "0.1.0";
          src = dewasm;
          cargoLock.lockFile = "${dewasm}/Cargo.lock";
          cargoBuildFlags = [ "-p" "dewasm" ];
          # The workspace's tests want fixtures and a wasm toolchain.
          doCheck = false;
        };

        # The pure-Go interpreter: mruby-go's wasm, translated to Go. Nothing
        # is compiled here -- the .wasm arrives built, and this is the one step
        # that turns it into Go source.
        #
        # go-mruby-pure's own two src/vm.c patches are not involved. Both are
        # performance work on the shape of the generated Go -- the send tail
        # split out of mrb_vm_exec, and the program counter cached in a local
        # -- and vm-split's header says a version bump needs the extraction
        # redone against the new source rather than the patch rebased, which
        # is borne out: 6 of their 15 hunks no longer apply. Behaviour does
        # not depend on either.
        mrubyvm = pkgs.runCommand "mrubyvm-gen"
          {
            nativeBuildInputs = [ dewasmBin pkgs.go ];
          } ''
            mkdir -p $out
            dewasm ${mruby-go.packages.${system}.mruby-wasm}/mruby.wasm \
              --target go --mode library --module-name Mrubyvm \
              --data-file $out/mruby_gen.dat -o $out/mruby_gen.go
            gofmt -w $out/mruby_gen.go
          '';
      in
      {
        packages = {
          default = mrubyvm;
          mrubyvm = mrubyvm;
          dewasm = dewasmBin;
        };

        devShells.default = pkgs.mkShell {
          packages = [ pkgs.go pkgs.gopls ];

          # The interpreter is Go source in deps/go-mruby-pure/mrubyvm, so
          # there is no C toolchain, no library to link and nothing for cgo to
          # do. Refresh it with:
          #
          #   nix build .#mrubyvm
          #   cp result/mruby_gen.* deps/go-mruby-pure/mrubyvm/
          shellHook = ''
            export CGO_ENABLED=0
            echo "Loaded Go $(go version | awk '{print $3}') (cgo disabled, pure-Go mruby)"
          '';
        };
      }
    );
}
