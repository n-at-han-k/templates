{
  description = "templates";

  outputs = { self }:
    let
      dirs = builtins.filter (name: (builtins.readDir ./.).${name} == "directory")
        (builtins.attrNames (builtins.readDir ./.));
    in
    {
      templates = builtins.listToAttrs (map (name: {
        inherit name;
        value = {
          path = ./. + "/${name}";
          description = (import (./. + "/${name}/flake.nix")).description;
        };
      }) dirs);
    };
}
