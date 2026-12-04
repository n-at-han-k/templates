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

        # syntax_tree is not in nixpkgs. It is pure Ruby (its only dependency
        # is prettier_print), so bundlerEnv builds it from nix/gems, which
        # bundix generated from nix/gems/Gemfile.lock.
        #
        # It is a CRuby tool: it parses with Ripper, which mruby does not
        # have. It runs here, on the .rb files, not inside the interpreter.
        rubyTools = pkgs.bundlerEnv {
          name = "ruby-tools";
          ruby = pkgs.ruby;
          gemdir = ./nix/gems;
        };
      in
      {
        devShells = {
          # Everyday shell: the mruby interpreter arrives as generated Go
          # source inside the go-mruby-pure module, so there is no C
          # toolchain, no library to link, and nothing for cgo to do.
          default = pkgs.mkShell {
            packages = [
              pkgs.go
              pkgs.gopls
              rubyTools # stree
            ];

            shellHook = ''
              export CGO_ENABLED=0
              echo "Loaded Go $(go version | awk '{print $3}') (cgo disabled, pure-Go mruby) + stree $(stree version)"
            '';
          };

          # Only for regenerating mrubyvm/ from a different mruby -- see
          # PRISM.md. This is the toolchain go-mruby-pure's own Makefile
          # wants: zig cc compiles mruby to wasm32-wasi, host ruby+rake drive
          # the mruby build and Prism's template generation, and dewasm
          # translates the wasm to Go. dewasm is not packaged in nixpkgs, so
          # cargo builds it from source and DEWASM_BIN points at the result.
          regen = pkgs.mkShell {
            packages = with pkgs; [
              go
              zig
              ruby
              rubyPackages.rake
              cargo
              rustc
              binaryen # wasm-opt, only needed with WASM_OPT=1
              perl # shasum, used by the Makefile's tarball check
              curl
              gnupatch
              gnumake
              gitMinimal
            ];

            shellHook = ''
              echo "Regen shell: zig $(zig version), ruby $(ruby -e 'print RUBY_VERSION'), cargo $(cargo --version | awk '{print $2}')"
              echo "Build dewasm, then: make DEWASM_BIN=/path/to/dewasm"
            '';
          };
        };
      }
    );
}
