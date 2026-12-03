{
  description = "Scoped tooling for a Johnny.Decimal project";
  inputs.nixpkgs.url = "https://flakehub.com/f/NixOS/nixpkgs/0.1";
  outputs = { nixpkgs, ... }: {
    devShells = nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" "aarch64-darwin" ] (
      system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
      in
      {
        default = pkgs.mkShellNoCC {
          packages = [
            pkgs.just
            pkgs.jujutsu
          ];
          shellHook = ''
            if [ -t 2 ] && [ "''${DEV_WELCOME:-1}" != 0 ]; then
              jj --version >&2
              if just --summary >/dev/null 2>&1; then
                just --list >&2
              fi
            fi
          '';
        };
      }
    );
  };
}
