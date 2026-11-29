# The dev shell for Vic's Yen and Vix, without flakes: `nix-shell`. Nixpkgs
# and Yen come from npins/sources.json (`npins update` moves them). flake.nix
# calls this file with its own inputs, so `nix develop` gives the same shell.
{
  sources ? import ./npins,
  system ? builtins.currentSystem,
  pkgs ? import sources.nixpkgs { inherit system; },
  # Yen's source. Yen itself is pure Nix with no dependencies, so a fleet
  # takes it as its own input; the shell needs it only to build the verifier.
  yen ? sources.yen,
}:

let
  # Yen's Lean 4 verifier: machine-checks a fleet's verdict
  # (`result.check.lean`), deploy waves and staged changes
  yen-cert-check = pkgs.callPackage "${yen}/lean/package.nix" { };

  # The checks Vix's CI runs on every fleet before building anything (its
  # "yen gate" job), for the flake in the current directory or the one given:
  # types and errors, Datalog invariants, and undefined references
  yen-gate = pkgs.writeShellApplication {
    name = "yen-gate";
    runtimeInputs = [ pkgs.jq ];
    text = ''
      flake="''${1:-.}"
      status=0
      gate() {
        result="$(nix eval --json "$flake#yen.$1")"
        if [ "$result" = "$2" ]; then
          echo "ok   yen.$1"
        else
          echo "FAIL yen.$1:" >&2
          jq . <<<"$result" >&2
          status=1
        fi
      }
      gate ok true
      gate errors '[]'
      gate check.violations '[]'
      gate undefined '[]'
      exit "$status"
    '';
  };
in

# mkShell, not mkShellNoCC: Vix's Rust tools (tools/) link with cc
pkgs.mkShell {
  packages = with pkgs; [
    # Writing and checking Yen modules and fleets: Yen's own checks are
    # nixfmt and statix (with the repo's statix.toml), and Vix adds deadnix
    # and nix-unit
    nixd
    nil
    nixfmt
    statix
    deadnix
    nix-unit
    npins
    nh # build and switch NixOS, nix-darwin and Home Manager configurations
    cachix # Vix's binary cache is vix.cachix.org
    just
    jq
    yen-gate

    # yen-cert-check, and Lean for working on the verifier itself (Yen's
    # lean/ directory)
    yen-cert-check
    lean4

    # Both repositories' documentation sites are Astro Starlight, generated
    # from the fleet (`nix run .#write-docs`, then pnpm)
    nodejs_24
    pnpm

    # Linting the generated GitHub workflows and shell scripts
    actionlint
    shellcheck
    gh

    # Vix's sops-secrets kit: sops with age keys derived from SSH keys
    sops
    age
    ssh-to-age

    # Vix's Rust tools (tools/, a Cargo workspace)
    cargo
    rustc
    clippy
    rustfmt
    rust-analyzer
  ];

  # Required by rust-analyzer
  env.RUST_SRC_PATH = "${pkgs.rustPlatform.rustLibSrc}";
}
