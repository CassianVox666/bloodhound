{
  lib,
  stdenv,
  blood,
}:

stdenv.mkDerivation {
  pname = "bloodhound";
  version = "0.1.0";

  src = lib.fileset.toSource {
    root = ./.;
    fileset = lib.fileset.unions [
      ./package.blood
      ./workspace.blood
      ./src
      ./vendor
    ];
  };

  nativeBuildInputs = [ blood ];

  buildPhase = ''
    runHook preBuild
    blood build --release -o bloodhound
    runHook postBuild
  '';

  installPhase = ''
    runHook preInstall
    mkdir -p $out/bin
    install -Dm755 bloodhound $out/bin/bloodhound
    runHook postInstall
  '';

  meta = {
    description = "Blazing-fast Linux junk cleaner, disk monitor, and filesystem space mapper with a batatui TUI";
    license = lib.licenses.mit;
    mainProgram = "bloodhound";
    platforms = lib.platforms.linux;
  };
}