# The LOKOxOMEGA dev shell, without flakes: `nix-shell`. Nixpkgs and fenix
# come from npins/sources.json (`npins update` moves them). flake.nix calls
# this file with its own inputs, so `nix develop` gives the same shell.
{
  sources ? import ./npins,
  system ? builtins.currentSystem,
  pkgs ? import sources.nixpkgs { inherit system; },
  fenix ? import sources.fenix { inherit pkgs; },
}:

let
  inherit (builtins.fromTOML (builtins.readFile ./rust-toolchain.toml)) toolchain;

  # Rust's release manifest for the exact version in rust-toolchain.toml,
  # fetched at evaluation time. fenix.fromToolchainFile would build the
  # download and import it (import from derivation), and then
  # `nix flake check --all-systems` couldn't evaluate the other systems.
  # Change the hash together with `channel`.
  manifest = builtins.fetchurl {
    url = "https://static.rust-lang.org/dist/channel-rust-${toolchain.channel}.toml";
    sha256 = "sha256-W3A3rtdDaQW5yOvFr5JVTfngRUCKKUqPCPIW/3aH0nM=";
  };

  # The exact release and components in rust-toolchain.toml, so every
  # contributor and agent builds with the same compiler, Clippy and rustfmt,
  # in or out of Nix
  rustToolchain = (fenix.fromManifestFile manifest).withComponents toolchain.components;
in

# mkShell, not mkShellNoCC: crates with build scripts and tests link with cc
pkgs.mkShell {
  packages = with pkgs; [
    # rustc, cargo, Clippy, rustfmt, rust-analyzer and the standard library's
    # source, all from rust-toolchain.toml
    rustToolchain

    # Cargo workspace tooling
    cargo-nextest # test runner
    cargo-edit # cargo add/rm/upgrade
    cargo-watch
    cargo-hack # check every feature combination of each crate
    cargo-semver-checks # crates are versioned independently (ADR 0007)

    # Dependency auditing: every dependency needs an owner, a licence and an
    # exit plan. cargo-deny checks licences, bans, sources and advisories
    # against deny.toml; cargo-audit checks Cargo.lock against the RustSec
    # database; cargo-machete finds dependencies nothing uses.
    cargo-deny
    cargo-audit
    cargo-machete

    # Typed configuration: Nickel (nickel eval, typecheck, format) and its
    # language server
    nickel
    nls

    # Nix: language server, formatter, linters, and npins for the flakeless
    # shell's pins
    nixd
    nixfmt
    statix
    deadnix
    npins
  ];

  # Required by rust-analyzer
  env.RUST_SRC_PATH = "${rustToolchain}/lib/rustlib/src/rust/library";

  passthru = { inherit rustToolchain; };
}
