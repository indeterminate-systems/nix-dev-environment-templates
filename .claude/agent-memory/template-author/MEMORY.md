# template-author memory

- `fenix.fromToolchainFile` (and `toolchainOf`) import a downloaded manifest (import from derivation), so `nix flake check --all-systems --no-build` fails for other systems. Fetch the manifest with `builtins.fetchurl` and use `fenix.fromManifestFile` instead (see `lokoxomega/shell.nix`).
- Templates that also work without flakes (`lokoxomega`, `vic`) define the shell in `shell.nix` with npins defaults; `flake.nix` passes its own inputs. `npins/` is committed there, unlike `flake.lock`.
