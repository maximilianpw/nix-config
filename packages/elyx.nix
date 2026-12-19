{
  fetchurl,
  lib,
  stdenvNoCC,
  unzip,
}:
stdenvNoCC.mkDerivation rec {
  pname = "elyx";
  version = "1.0.1";

  # Update the release UUID and SHA-512 together from the macOS feed:
  # https://updates.elyx.design/public/890bfdbe18a861eae8eb8d2a3ec8323a/latest-mac.yml
  src = fetchurl {
    url = "https://updates.elyx.design/public/builds/e2a3ebfa-2acd-43e0-b2bf-a505185a074d/Elyx-${version}-arm64-mac.zip";
    hash = "sha512-WeZ4wcWzBQ8zb55ilu9BjeF+Xsqu7ofSSjaNdiLBSsIkIOpdcdVB45YI3CZu/qgF3jGgObAh3n2ENN5zFwKHaA==";
  };

  nativeBuildInputs = [unzip];
  sourceRoot = ".";
  # Preserve the notarized bundle, including the bundled CLI's signature.
  dontFixup = true;
  installPhase = ''
    runHook preInstall
    mkdir -p "$out/Applications" "$out/bin"
    mv Elyx.app "$out/Applications/"
    ln -s "$out/Applications/Elyx.app/Contents/Resources/bin/elyx" "$out/bin/elyx"
    runHook postInstall
  '';

  meta = {
    description = "Design editor and CLI for working with AI agents";
    homepage = "https://elyx.design/";
    license = lib.licenses.unfree;
    mainProgram = "elyx";
    platforms = ["aarch64-darwin"];
    sourceProvenance = [lib.sourceTypes.binaryNativeCode];
  };
}
