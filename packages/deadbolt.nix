# Deadbolt's dev-channel release builds, pinned by update-deadbolt.sh. On
# Linux the tarball holds the headless CLI/daemon and the app (deadbolt-ui);
# on macOS Deadbolt.app carries the CLI and the Touch ID helper in
# Contents/Helpers, so the CLI finds its app and enclave through the bundle.
{
  autoPatchelfHook,
  fetchurl,
  fontconfig,
  lib,
  libGL,
  libX11,
  libXcursor,
  libXi,
  libxkbcommon,
  stdenv,
  stdenvNoCC,
  unzip,
  vulkan-loader,
  wayland,
}: let
  release = lib.importJSON ./deadbolt-release.json;
  inherit (release) version;
  system = stdenv.hostPlatform.system;
  isDarwin = stdenv.hostPlatform.isDarwin;
  src = fetchurl (release.sources.${system} or (throw "deadbolt: unsupported system ${system}"));

  extension = stdenvNoCC.mkDerivation {
    pname = "deadbolt-extension";
    inherit version;
    src = fetchurl release.extension;
    nativeBuildInputs = [unzip];
    dontUnpack = true;
    installPhase = ''
      runHook preInstall
      unzip -q "$src" -d "$out"
      runHook postInstall
    '';
  };

  meta = {
    description = "Decentralized password manager that syncs devices peer to peer";
    homepage = "https://github.com/anomalyco/deadbolt";
    license = lib.licenses.unfree;
    mainProgram = "deadbolt";
    platforms = builtins.attrNames release.sources;
    sourceProvenance = [lib.sourceTypes.binaryNativeCode];
  };
  passthru = {
    inherit extension;
    updateScript = ./update-deadbolt.sh;
  };
in
  if isDarwin
  then
    stdenvNoCC.mkDerivation {
      pname = "deadbolt";
      inherit version src meta passthru;
      nativeBuildInputs = [unzip];
      sourceRoot = ".";
      dontBuild = true;
      # Never modify the upstream-signed bundle.
      dontFixup = true;
      installPhase = ''
        runHook preInstall
        mkdir -p "$out/Applications" "$out/bin"
        cp -R Deadbolt.app "$out/Applications/"
        ln -s ../Applications/Deadbolt.app/Contents/Helpers/deadbolt "$out/bin/deadbolt"
        runHook postInstall
      '';
      # Only verify the signature: executing anything in the bundle makes macOS
      # tag it com.apple.macl (App Management protection), after which the
      # daemon cannot clear the output's flags and the build fails.
      doInstallCheck = true;
      installCheckPhase = ''
        /usr/bin/codesign --verify --deep --strict "$out/Applications/Deadbolt.app"
      '';
    }
  else
    stdenv.mkDerivation {
      pname = "deadbolt";
      inherit version src meta passthru;
      sourceRoot = ".";
      dontBuild = true;
      nativeBuildInputs = [autoPatchelfHook];
      buildInputs = [stdenv.cc.cc.lib];
      # deadbolt-ui loads its windowing, font and GPU libraries at runtime.
      appendRunpaths = map (pkg: "${lib.getLib pkg}/lib") [
        fontconfig
        libGL
        libX11
        libXcursor
        libXi
        libxkbcommon
        vulkan-loader
        wayland
      ];
      installPhase = ''
        runHook preInstall
        install -Dm755 -t "$out/bin" deadbolt deadbolt-ui
        runHook postInstall
      '';
      doInstallCheck = true;
      installCheckPhase = ''
        "$out/bin/deadbolt" --version
      '';
    }
