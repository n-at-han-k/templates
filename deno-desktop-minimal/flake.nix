{
  description = "Minimal Deno desktop (webview) app";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      # Only x86_64-linux has prebuilt hashes below; add more to `targets`.
      systems = [ "x86_64-linux" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});

      pname = "deno-desktop-minimal";
      version = "0.1.0";

      # Permissions baked into the compiled app.
      permissions = [
        "--allow-env"
        "--allow-net"
      ];
    in
    {
      packages = forAllSystems (
        pkgs:
        let
          inherit (pkgs) lib deno;

          # `deno desktop` downloads two prebuilt artifacts at build time, which
          # the nix sandbox forbids, so fetch them here instead:
          #  - libdenort: the runtime, handed over via DENORT_DESKTOP_BIN
          #  - laufey_webview: the native launcher, pre-seeded into
          #    $DENO_DIR/laufey/<ver>/webview/<triple>/
          # Both are pinned by the deno release. When nixpkgs bumps deno, the
          # libdenort hash breaks; the build log names the new laufey version.
          laufeyVersion = "0.7.0";
          targets = {
            x86_64-linux = {
              triple = "x86_64-unknown-linux-gnu";
              libdenortHash = "sha256-K6KeOvGYNy80h0zF5uRetr7OgAuerBenMRJL79Saj7I=";
              laufeyHash = "sha256-b0xeBfk0Eowdd/ehzI6FkzEXHPiomg0uGfXAfPCBsjU=";
            };
          };
          target =
            targets.${pkgs.stdenv.hostPlatform.system}
              or (throw "${pname}: no prebuilt hashes for ${pkgs.stdenv.hostPlatform.system}");
          libdenortZip = pkgs.fetchurl {
            url = "https://dl.deno.land/release/v${deno.version}/libdenort-${target.triple}.zip";
            hash = target.libdenortHash;
          };
          laufeyTarball = pkgs.fetchurl {
            url = "https://github.com/littledivy/laufey/releases/download/v${laufeyVersion}/laufey-webview-${target.triple}.tar.gz";
            hash = target.laufeyHash;
          };

          # npm/jsr dependencies, fetched with network (fixed-output derivation).
          # After adding/changing deps: set outputHash = lib.fakeHash, build,
          # and paste the hash from the error.
          denoDeps = pkgs.stdenvNoCC.mkDerivation {
            name = "${pname}-deps-${version}";
            src = ./.;
            nativeBuildInputs = [
              deno
              pkgs.cacert
            ];
            dontConfigure = true;
            buildPhase = ''
              export DENO_DIR=$out
              deno install --entrypoint main.ts
              mkdir -p $out/npm
            '';
            # Keep only package contents: sqlite caches and npm packuments
            # (registry.json) change over time and would break the hash.
            installPhase = ''
              find $out -maxdepth 1 -type f -delete
              rm -rf $out/gen $out/location_data
              find $out/npm -name registry.json -delete
            '';
            dontFixup = true;
            outputHashMode = "recursive";
            outputHashAlgo = "sha256";
            outputHash = "sha256-BPFJR40P8bsiM0fYkK8LlU0jFsXbmIs1OmcKuK49RQQ=";
          };

          app = pkgs.stdenv.mkDerivation {
            inherit pname version;
            src = ./.;
            nativeBuildInputs = with pkgs; [
              deno
              unzip
              autoPatchelfHook
              makeWrapper
              wrapGAppsHook3
            ];
            buildInputs = with pkgs; [
              gtk3
              cairo
              glib
              webkitgtk_4_1
              libsoup_3
              glib-networking
              stdenv.cc.cc.lib
            ];
            dontStrip = true;
            dontWrapGApps = true;
            buildPhase = ''
              runHook preBuild
              export HOME=$TMPDIR
              export DENO_DIR=$TMPDIR/deno
              cp -r ${denoDeps} $DENO_DIR
              chmod -R u+w $DENO_DIR

              mkdir -p $TMPDIR/denort
              unzip -q ${libdenortZip} -d $TMPDIR/denort
              export DENORT_DESKTOP_BIN=$(echo $TMPDIR/denort/libdenort*)

              laufeyDir=$DENO_DIR/laufey/${laufeyVersion}/webview/${target.triple}
              mkdir -p $laufeyDir
              tar xzf ${laufeyTarball} -C $laufeyDir
              echo v${laufeyVersion} > $laufeyDir/.downloaded

              deno desktop --cached-only ${lib.escapeShellArgs permissions} \
                --backend webview --output ./${pname} main.ts
              runHook postBuild
            '';
            installPhase = ''
              runHook preInstall
              mkdir -p $out/lib $out/share/applications
              cp -r ./${pname} $out/lib/${pname}
              mv $out/lib/${pname}/*.desktop $out/share/applications/
              runHook postInstall
            '';
            # The launcher must stay next to its .so, so wrap from bin/.
            postFixup = ''
              makeWrapper $out/lib/${pname}/${pname} $out/bin/${pname} \
                "''${gappsWrapperArgs[@]}" \
                --set LAUFEY_RUNTIME_PATH $out/lib/${pname}/${pname}.so
            '';
            meta.mainProgram = pname;
          };
        in
        {
          default = app;
          deps = denoDeps;
        }
      );

      apps = forAllSystems (pkgs: {
        default = {
          type = "app";
          program = nixpkgs.lib.getExe self.packages.${pkgs.stdenv.hostPlatform.system}.default;
        };
      });

      devShells = forAllSystems (pkgs: {
        default = pkgs.mkShell {
          packages = [ pkgs.deno ];
        };
      });
    };
}
