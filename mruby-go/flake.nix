{
  description = "mruby-go";

  inputs = {
    flake-parts.url = "github:hercules-ci/flake-parts";
    git-hooks-nix.url = "github:cachix/git-hooks.nix";
    git-hooks-nix.inputs.nixpkgs.follows = "nixpkgs";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

    # For the wasm output only: its zig toolchain wrappers, the guest ABI
    # shim the Go host drives, and its wasi puts gem.
    go-mruby-pure = {
      url = "github:dewasm/go-mruby-pure";
      flake = false;
    };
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

          mrubySrc = pkgs.fetchFromGitHub {
            owner = "mruby";
            repo = "mruby";
            rev = "6973b22885b1d76868832d4a1c83fca5304af3b6";
            hash = "sha256-6CE+4VITd3zd7bQHGgLuc+3zKEyXC+a+q9JFYHnV5aM=";
            fetchSubmodules = true;
          };

          # The gem set and defines, kept apart from the toolchain so the native
          # build and the wasm build are the same interpreter.
          #
          # MRC_DEBUG is what keeps Prism's serializer. mruby-compiler otherwise
          # compiles Prism with PRISM_BUILD_MINIMAL, which becomes
          # PRISM_EXCLUDE_SERIALIZATION in prism/excludes.h and drops
          # pm_serialize() -- the entry point Prism's Ruby AST is built from, and
          # so what syntax_tree's parser ultimately stands on.
          #
          # mruby-encoding is here because that deserializer asks strings for
          # #encoding and #force_encoding, which the default gembox omits.
          # Everything that computes: no mruby-io, mruby-dir, mruby-socket,
          # mruby-process, mruby-signal, mruby-env or mruby-errno, because none
          # of them build for wasm32-wasi, which has no operating system under
          # it. The native build adds those back; the wasm build gets its stdout
          # from go-mruby-pure's wasi puts gem instead.
          gems = pkgs.writeText "gems.rb" ''
            conf.cc.defines << 'MRC_DEBUG'
            conf.gembox 'stdlib'
            conf.gembox 'stdlib-ext'
            conf.gembox 'math'
            conf.gembox 'metaprog'
            conf.gem core: 'mruby-encoding'
            conf.gem '${./mruby}'
          '';

          mruby = pkgs.stdenv.mkDerivation {
            pname = "mruby";
            version = "unstable";
            src = mrubySrc;

            nativeBuildInputs = with pkgs; [
              ruby
              bison
            ];

            dontConfigure = true;

            buildConfig = pkgs.writeText "build_config.rb" ''
              MRuby::Build.new do |conf|
                conf.toolchain
                instance_eval(File.read('${gems}'))

                # The host has an operating system, so this build takes the I/O
                # gems and the commands. Kernel#puts and Kernel#warn come from
                # mruby-io.
                conf.gembox 'stdlib-io'
                conf.gem core: 'mruby-bin-mruby'
                conf.gem core: 'mruby-bin-mrbc'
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

          # The same interpreter, compiled to wasm32-wasi instead of a native
          # library, linked as a reactor behind go-mruby-pure's guest ABI shim.
          # mruby-go-pure takes this as a flake input and translates it to Go.
          mrubyWasm = pkgs.stdenv.mkDerivation {
            pname = "mruby-wasm";
            version = "unstable";
            src = mrubySrc;

            # zig 0.16, not the default 0.17: compiling zig's own
            # setjmp/longjmp runtime (rt.c) with 0.17 leaves __c_longjmp
            # undefined, so every mruby object that can raise fails to link
            # against the wasm exception-handling tag. 0.16 defines it.
            nativeBuildInputs = [
              pkgs.ruby
              pkgs.zig_0_16
            ];

            dontConfigure = true;

            GO_MRUBY_PURE = inputs.go-mruby-pure;

            # A host build for mrbc alone, then the cross build. The gem set is
            # the shared one, plus the wasi puts gem that gives the guest a
            # stdout.
            buildConfig = pkgs.writeText "wasm_build_config.rb" ''
              MRuby::Lockfile.disable

              MRuby::Build.new do |conf|
                conf.toolchain
                conf.build_mrbc_exec
                conf.disable_libmruby
              end

              wasm = MRuby::CrossBuild.new('wasm32-wasi') do |conf|
                tools = File.join(ENV.fetch('GO_MRUBY_PURE'), 'tools')
                conf.cc.command = File.join(tools, 'mruby-cc.sh')
                conf.linker.command = File.join(tools, 'mruby-cc.sh')
                conf.archiver.command = File.join(tools, 'mruby-ar.sh')
                conf.archiver.archive_options = 'rcs "%{outfile}" %{objs}'
                conf.exts.executable = '.wasm'

                %w[MRB_INT32 MRB_WORD_BOXING MRB_UTF8_STRING MRB_USE_DEBUG_HOOK]
                  .each { |d| conf.cc.defines << d }

                instance_eval(File.read('${gems}'))

                conf.gem File.join(ENV.fetch('GO_MRUBY_PURE'), 'wasm', 'mruby-wasi-puts')
              end

              shim_obj = File.join(wasm.build_dir, 'shim.o')
              file shim_obj => [ENV.fetch('SHIM_SRC'), MRUBY_CONFIG, wasm.libmruby_static] do
                wasm.cc.run(shim_obj, ENV.fetch('SHIM_SRC'), %w[MRB_USE_BIGINT],
                            [File.join(wasm.build_dir, 'include')])
              end
              task :all => shim_obj
            '';

            buildPhase = /* bash */ ''
              runHook preBuild

              # zig insists on a writable cache.
              export ZIG_GLOBAL_CACHE_DIR="$TMPDIR/zig-cache"
              export ZIG_LOCAL_CACHE_DIR="$TMPDIR/zig-cache-local"
              mkdir -p "$ZIG_GLOBAL_CACHE_DIR" "$ZIG_LOCAL_CACHE_DIR"

              # Nix's stdenv sets LD=ld, and mruby's build uses $LD as the link
              # command for the host mrbc; bare ld links without libc.
              export LD="$CC"

              # The shim is written against mruby 4.0, where the size of a
              # Bignum's limb array was mrb_bint_size(mrb, v). On this revision
              # that accessor is mrb_bint_abs_bytes(v) -- the magnitude's size in
              # bytes, which is the bound the shim wants -- and it takes no
              # mrb_state.
              cp "$GO_MRUBY_PURE/wasm/src/shim.c" shim.c
              chmod u+w shim.c
              substituteInPlace shim.c \
                --replace-fail 'mrb_bint_size(mrb, v)' 'mrb_bint_abs_bytes(v)'
              export SHIM_SRC="$PWD/shim.c"

              export MRUBY_CONFIG="$buildConfig"
              export MRUBY_BUILD_DIR="$PWD/build-wasm"
              export OPT=-O2

              rake

              # setjmp/longjmp lowers onto the wasm exception-handling proposal,
              # and its runtime support is one file in zig's bundled wasi libc.
              rt_c="$(zig env | sed -n 's/.*\.lib_dir = "\(.*\)",/\1/p')/libc/wasi/libc-top-half/musl/src/setjmp/wasm32/rt.c"
              test -f "$rt_c" || { echo "rt.c not found at $rt_c" >&2; exit 1; }
              "$GO_MRUBY_PURE/tools/mruby-cc.sh" -c -o rt.o "$rt_c"

              # A reactor leaves the instance alive for the host to call into,
              # which is what the shim's ABI expects.
              zig cc -target wasm32-wasi -mexec-model=reactor \
                -Wl,--strip-debug -Wl,-z,stack-size=1048576 \
                -o mruby.wasm \
                build-wasm/wasm32-wasi/shim.o rt.o \
                build-wasm/wasm32-wasi/lib/libmruby.a

              runHook postBuild
            '';

            installPhase = /* bash */ ''
              runHook preInstall
              mkdir -p $out
              cp mruby.wasm $out/
              runHook postInstall
            '';
          };
        in
        {
          pre-commit = {
            check.enable = true;
            settings.hooks.nixfmt.enable = true;
          };

          packages = {
            default = mruby;
            inherit mruby;
            mruby-wasm = mrubyWasm;
          };

          devShells.default = pkgs.mkShell {
            packages =
              (with pkgs; [
                go
                gopls
                gcc
                pkg-config
                ruby
                mruby
              ])
              ++ hooks.enabledPackages;

            shellHook = ''
              ln -sfn ${hooks.configFile} .pre-commit-config.yaml
              ${hooks.package}/bin/prek install \
                --git-dir "$(git rev-parse --path-format=absolute --git-common-dir)" \
                -c .pre-commit-config.yaml -t pre-commit >/dev/null
              export MRUBY_ROOT="${mruby}"
              export CGO_CFLAGS="-I${mruby}/include"
              export CGO_LDFLAGS="-L${mruby}/lib -lmruby -lm"
              echo "Loaded Go $(go version | awk '{print $3}') + mruby (Prism) at $MRUBY_ROOT"
            '';
          };
        };
    };
}
