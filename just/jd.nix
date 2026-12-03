{
  stdenvNoCC,
  makeWrapper,
  bash,
  jq,
  coreutils,
  findutils,
  gnugrep,
  gnused,
  fetchFromGitHub,
}:
stdenvNoCC.mkDerivation {
  pname = "jd";
  version = "5.5.0";
  src = fetchFromGitHub {
    owner = "johnnydecimal";
    repo = "cli.johnnydecimal.com";
    rev = "dd241b553700f20c512480f7d51cf5335372d42a";
    hash = "sha256-k2SZer2s5F7H5vpkhz0zWqd5dkxXEFGrv4mmHehHVHU=";
  };
  nativeBuildInputs = [ makeWrapper ];
  installPhase = ''
    runHook preInstall
    mkdir -p "$out/share/johnnydecimal/cli"
    cp -r bin lib templates "$out/share/johnnydecimal/cli/"
    patchShebangs --host "$out/share/johnnydecimal/cli"
    makeWrapper "$out/share/johnnydecimal/cli/bin/jd" "$out/bin/jd" \
      --prefix PATH : ${
        builtins.concatStringsSep ":" (
          map (p: "${p}/bin") [
            bash
            jq
            coreutils
            findutils
            gnugrep
            gnused
          ]
        )
      }
    runHook postInstall
  '';
  meta.mainProgram = "jd";
}
