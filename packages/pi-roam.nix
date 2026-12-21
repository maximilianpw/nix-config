{
  fetchurl,
  lib,
  patchelf,
  stdenv,
}: let
  # Pin the complete stable manifest so Node, esbuild and the SSH daemons
  # stay in sync with the server. https://dl.earendil.com/pi-roam/stable/manifest.json
  release = lib.importJSON ./pi-roam-release.json;
  inherit (release) pieces;
  fetchPiece = piece:
    fetchurl {
      url = "https://dl.earendil.com/pi-roam/stable/files/${piece.file}";
      inherit (piece) sha256;
    };
in
  stdenv.mkDerivation {
    pname = "pi-roam";
    version = release.build;
    dontUnpack = true;
    dontBuild = true;
    # The daemons are copied to remote machines. Only patch the local Node.
    dontFixup = true;
    nativeBuildInputs = [patchelf];

    installPhase = ''
      runHook preInstall
      app="$out/libexec/pi-roam"
      mkdir -p "$out/bin" "$app/node" "$app/pi-env"
      tar -xzf ${fetchPiece pieces.pi-roam} -C "$app"
      tar -xzf ${fetchPiece pieces.node.linux-x64} -C "$app/node"
      for daemon in ${lib.concatMapStringsSep " " (piece: toString (fetchPiece piece)) (lib.attrValues pieces.piEnv)}; do
        tar -xzf "$daemon" -C "$app/pi-env"
      done
      patchelf --set-interpreter "$(cat "$NIX_CC/nix-support/dynamic-linker")" \
        --set-rpath "${lib.makeLibraryPath [stdenv.cc.cc.lib]}" "$app/node/bin/node"
      patchShebangs "$app/bin/pi-roam"
      ln -s ../libexec/pi-roam/bin/pi-roam "$out/bin/pi-roam"
      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck
      "$out/bin/pi-roam" --version
      "$out/libexec/pi-roam/node/bin/esbuild" --version
      "$out/libexec/pi-roam/pi-env/pi-env-linux-x64/pi-env" --version
      runHook postInstallCheck
    '';

    meta = {
      description = "Self-hosted Pi Roam server and command-line client";
      homepage = "https://docs.earendil.com/pi/latest/roam";
      license = lib.licenses.mit;
      platforms = ["x86_64-linux"];
      mainProgram = "pi-roam";
      sourceProvenance = [lib.sourceTypes.binaryNativeCode];
    };
  }
