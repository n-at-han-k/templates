{
  perSystem =
    { pkgs, ... }:
    let
      nodeVersion = 24;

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
      packages = {
        expo = web;
        inherit web;
        default = web;
      };

      devShells.expo = pkgs.mkShellNoCC {
        packages = [ nodejs ];
      };
    };
}
