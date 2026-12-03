{
  description = "Just workflows for composing Nix and Johnny.Decimal projects";
  inputs.nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.1";
  outputs =
    { nixpkgs, ... }:
    let
      eachSystem = nixpkgs.lib.genAttrs [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
    in
    {
      lib.tools = import ./tools.nix;
      devShells = eachSystem (
        system:
        let
          pkgs = nixpkgs.legacyPackages.${system};
          tools = import ./tools.nix { inherit pkgs; };
        in
        {
          default = pkgs.mkShellNoCC {
            inherit (tools) packages;
            shellHook = ''
              export JD_CONFIG="''${JD_CONFIG:-$PWD/.jd/config.json}"
              ${tools.shellHook}
            '';
          };
        }
      );
      formatter = eachSystem (system: nixpkgs.legacyPackages.${system}.nixfmt);
    };
}
