{
  description = "Dark PWA - preact-iso SSR";

  inputs = {
    flake-parts.url = "github:hercules-ci/flake-parts";
    git-hooks-nix.url = "github:cachix/git-hooks.nix";
    git-hooks-nix.inputs.nixpkgs.follows = "nixpkgs";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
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
        { config, pkgs, self', ... }:
        let
          hooks = config.pre-commit.settings;

          # Vite build (client + SSR bundle + PWA). dist/ is the build output.
          web = pkgs.buildNpmPackage {
            pname = "dark-pwa-web";
            version = "0.1.0";
            src = ./.;

            npmDeps = pkgs.importNpmLock { npmRoot = ./.; };
            npmConfigHook = pkgs.importNpmLock.npmConfigHook;

            installPhase = ''
              runHook preInstall
              mkdir -p $out
              cp -r dist $out/dist
              runHook postInstall
            '';
          };
        in
        {
          pre-commit = {
            check.enable = true;
            settings.hooks.nixfmt.enable = true;
          };

          packages.dark-pwa = pkgs.buildGoModule {
            pname = "dark-pwa";
            version = "0.1.0";
            src = ./.;
            subPackages = [ "cmd" ];
            vendorHash = null;

            # Bundle the built web assets next to the binary so the server
            # finds dist/ at runtime (dist/routes.json is generated at build time).
            # node is needed at runtime for the SSR bridge (entry-server.js).
            postInstall = ''
              mkdir -p $out/share/dark-pwa
              cp -r ${web}/dist $out/share/dark-pwa/dist
              mv $out/bin/cmd $out/bin/dark-pwa
              wrapProgram $out/bin/dark-pwa \
                --chdir $out/share/dark-pwa \
                --prefix PATH : ${pkgs.lib.makeBinPath [ pkgs.nodejs_22 ]}
            '';
            nativeBuildInputs = [ pkgs.makeWrapper ];
          };

          packages.default = self'.packages.dark-pwa;

          apps.default = {
            type = "app";
            program = "${self'.packages.default}/bin/dark-pwa";
          };

          devShells.default = pkgs.mkShell {
            packages =
              (with pkgs; [
                go
                gopls
                gotools
                go-tools
                nodejs_22
              ])
              ++ hooks.enabledPackages;
            shellHook = ''
              ln -sfn ${hooks.configFile} .pre-commit-config.yaml
              ${hooks.package}/bin/prek install \
                --git-dir "$(git rev-parse --path-format=absolute --git-common-dir)" \
                -c .pre-commit-config.yaml -t pre-commit >/dev/null
            '';
          };
        };
    };
}
