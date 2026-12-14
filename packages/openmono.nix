{
  lib,
  stdenvNoCC,
  fetchurl,
  unzip,
}:
stdenvNoCC.mkDerivation rec {
  pname = "openmono";
  version = "1.002";

  src = fetchurl {
    url = "https://github.com/anomalyco/openmono/releases/download/v${version}/OpenMonoAll-${version}.zip";
    hash = "sha256-fi2D/WhQQ/wD8dc3kfCqi6PEgdEeMTdwFPnI8n6MOg4=";
  };

  nativeBuildInputs = [unzip];
  sourceRoot = ".";
  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    mkdir -p "$out/share/fonts/truetype" "$out/share/doc/openmono"
    for family in OpenMono OpenMonoKinky OpenMonoNerd; do
      install -m444 "$family-${version}"/ttf/*.ttf "$out/share/fonts/truetype/"
      install -Dm444 "$family-${version}/OFL.txt" "$out/share/doc/openmono/$family-OFL.txt"
    done
    cp -R "OpenMonoNerd-${version}/licenses" "$out/share/doc/openmono/nerd-fonts-licenses"

    runHook postInstall
  '';

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck

    for family in OpenMono OpenMonoKinky OpenMonoNerd; do
      for font in "$family-${version}"/ttf/*.ttf; do
        cmp "$font" "$out/share/fonts/truetype/''${font##*/}"
      done
      for style in Regular Bold Italic BoldItalic; do
        test -s "$out/share/fonts/truetype/$family-$style.ttf"
      done
      test -s "$out/share/doc/openmono/$family-OFL.txt"
    done
    test -s "$out/share/doc/openmono/nerd-fonts-licenses/nerd-fonts.txt"

    runHook postInstallCheck
  '';

  meta = {
    description = "OpenMono, OpenMono Kinky and OpenMono Nerd monospace font families";
    homepage = "https://openmono.com";
    license = lib.licenses.ofl;
    platforms = lib.platforms.all;
  };
}
