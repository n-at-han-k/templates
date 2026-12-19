{
  description = "expo web";

  inputs = {
    flake-parts.url = "github:hercules-ci/flake-parts";
    flake-parts.inputs.nixpkgs-lib.follows = "nixpkgs";
    git-hooks-nix.url = "github:cachix/git-hooks.nix";
    git-hooks-nix.inputs.nixpkgs.follows = "nixpkgs";
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs =
    inputs@{ flake-parts, ... }:
    flake-parts.lib.mkFlake { inherit inputs; } {
      imports = [
        inputs.git-hooks-nix.flakeModule
        ./expo/flake-module.nix
      ];

      systems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];

      perSystem =
        {
          config,
          pkgs,
          self',
          ...
        }:
        let
          hooks = config.pre-commit.settings;
          # The Expo web export (dist), embedded in a small Go server,
          # packaged as a from-scratch Docker image.
          dist = self'.packages.expo;

          serverBin = pkgs.runCommand "expo-web-server" { nativeBuildInputs = [ pkgs.go ]; } ''
            mkdir -p build/bin
            cp ${./main.go} build/main.go
            cp ${./go.mod} build/go.mod
            cp -r ${dist} build/dist

            export GOCACHE=$TMPDIR/go-cache
            export CGO_ENABLED=0

            cd build
            go build -trimpath -ldflags="-s -w" -o bin/expo-web-server .
            mkdir -p $out/bin
            cp bin/expo-web-server $out/bin/
          '';
          # From-scratch image: a single layer with the statically linked
          # server (dist embedded). No base image contents.
          dockerImage = pkgs.dockerTools.buildImage {
            name = "expo-minimal-web";
            tag = "latest";
            copyToRoot = [ serverBin ];
            config = {
              Cmd = [ "/bin/expo-web-server" ];
              ExposedPorts = {
                "8080/tcp" = { };
              };
              Env = [ "PORT=8080" ];
            };
          };
        in
        {
          pre-commit = {
            check.enable = true;
            settings.hooks.nixfmt.enable = true;
          };

          packages.docker = dockerImage;

          checks.docker-size = pkgs.runCommand "expo-minimal-web-docker-size-check" { } ''
            if [ "$(stat -c %s ${dockerImage})" -gt $((50 * 1024 * 1024)) ]; then
              echo "error: docker image is over 50MB" >&2
              exit 1
            fi
            touch $out
          '';

          devShells.default = pkgs.mkShell {
            packages =
              (with pkgs; [
                go
                gopls
                gotools
                go-tools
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
