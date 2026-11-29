{
  description = "A Nix-flake-based development environment for Vic's Yen and Vix: Nix tooling, Yen's Lean verifier, docs and secrets";

  inputs = {
    nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.1"; # unstable Nixpkgs
    # Only the source: the shell builds Yen's verifier from its lean/
    # directory with this flake's Nixpkgs
    yen = {
      url = "github:vic/yen";
      flake = false;
    };
  };

  outputs =
    { self, ... }@inputs:

    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
        "aarch64-darwin"
      ];
      forEachSupportedSystem =
        f:
        inputs.nixpkgs.lib.genAttrs supportedSystems (
          system:
          f {
            inherit system;
            pkgs = import inputs.nixpkgs { inherit system; };
          }
        );
    in
    {
      devShells = forEachSupportedSystem (
        { pkgs, system }:
        {
          # The shell is defined in shell.nix, so it also works without
          # flakes; here it gets this flake's inputs instead of npins
          # (nixfmt, the formatter, is in its packages)
          default = import ./shell.nix {
            inherit pkgs system;
            inherit (inputs) yen;
          };
        }
      );

      formatter = forEachSupportedSystem ({ pkgs, ... }: pkgs.nixfmt);
    };
}
