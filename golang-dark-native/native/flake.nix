{
  description = "Expo web build for the native app";

  inputs.nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";

  outputs =
    { self, nixpkgs }:
    let
      nodeVersion = 24;

      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];
      forEachSupportedSystem =
        f:
        nixpkgs.lib.genAttrs supportedSystems (
          system:
          f {
            inherit system;
            pkgs = import nixpkgs { inherit system; };
          }
        );
    in
    {
      packages = forEachSupportedSystem (
        { pkgs, system }:
        let
          nodejs = pkgs."nodejs_${toString nodeVersion}";
          web = pkgs.buildNpmPackage {
            pname = "native-web";
            version = "1.0.0";
            src = ./.;

            inherit nodejs;

            npmDeps = pkgs.importNpmLock { npmRoot = ./.; };
            npmConfigHook = pkgs.importNpmLock.npmConfigHook;

            # The web bundle is pure JavaScript; nothing needs a native rebuild.
            npmRebuild = false;

            env = {
              CI = "1";
              EXPO_NO_TELEMETRY = "1";
              EXPO_OFFLINE = "1";
            };

            buildPhase = ''
              runHook preBuild

              export HOME="$TMPDIR"
              npx expo export --platform web --output-dir dist

              runHook postBuild
            '';

            installPhase = ''
              runHook preInstall

              mkdir -p "$out"
              cp -r dist/. "$out/"

              runHook postInstall
            '';
          };
        in
        {
          inherit web;
          default = web;
        }
      );

      devShells = forEachSupportedSystem (
        { pkgs, system }:
        {
          default = pkgs.mkShellNoCC {
            packages = [ pkgs."nodejs_${toString nodeVersion}" ];
          };
        }
      );
    };
}
