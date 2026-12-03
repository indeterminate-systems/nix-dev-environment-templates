{ pkgs }:
let
  jd = pkgs.callPackage ./jd.nix { };
  workflow = pkgs.writeShellApplication {
    name = "jjoshd";
    runtimeInputs = [
      pkgs.python3
      pkgs.git
      pkgs.jujutsu
      jd
    ];
    text = ''
      export JJOSHD_SCOPED=${./scoped}
      exec python3 ${./workflow.py} "$@"
    '';
  };
  welcome = pkgs.writeShellScriptBin "dev-welcome" ''
    if [ -t 2 ] && [ "''${DEV_WELCOME:-1}" != 0 ]; then
      just --version >&2
      if just --summary >/dev/null 2>&1; then
        just --list >&2
      fi
    fi
  '';
in
{
  inherit jd workflow welcome;
  packages = [
    pkgs.just
    pkgs.jujutsu
    pkgs.josh
    pkgs.nixfmt
    workflow
    jd
    welcome
  ];
  shellHook = "dev-welcome";
}
