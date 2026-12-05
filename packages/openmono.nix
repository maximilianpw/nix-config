{
  lib,
  stdenvNoCC,
  fetchurl,
  unzip,
}:
stdenvNoCC.mkDerivation rec {
  pname = "openmono";
  version = "1.001";

  src = fetchurl {
    url = "https://github.com/anomalyco/openmono/releases/download/v${version}/OpenMonoAll-${version}.zip";
    hash = "sha256-lCTswIYVC5q++nyJJ7R08ridjVaFpeBnuJMygJwjDmY=";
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

    test "$(find "$out/share/fonts/truetype" -name '*.ttf' | wc -l)" -eq 184
    for family in OpenMono OpenMonoKinky OpenMonoNerd; do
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
