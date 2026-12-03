{
  description = "A Johnny.Decimal Josh monorepo";
  inputs.catalog.url = "github:indeterminate-systems/nix-dev-environment-templates";
  inputs.vic.url = "github:indeterminate-systems/nix-dev-environment-templates?dir=vic";
  outputs =
    { catalog, vic, ... }:
    {
      inherit (vic) formatter;
      devShells = builtins.mapAttrs (
        system: pkgs:
        let
          tools = catalog.lib.justTools { inherit pkgs; };
        in
        {
          default = pkgs.mkShellNoCC {
            inputsFrom = [ vic.devShells.${system}.default ];
            packages = tools.packages ++ [ pkgs.direnv ];
            shellHook = ''
              export JD_CONFIG="$PWD/.jd/config.json"
              export YEN_TEMPLATES="path:${vic.lib.yen.outPath}"
              ${tools.shellHook}
            '';
          };
        }
      ) vic.lib.nixpkgs;
    };
}
