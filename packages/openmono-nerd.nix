{
  lib,
  stdenvNoCC,
  openmono,
  nerd-font-patcher,
  python3,
}: let
  python = python3.withPackages (ps: [ps.fonttools]);
in
  stdenvNoCC.mkDerivation {
    pname = "openmono-nerd";
    inherit (openmono) version;
    dontUnpack = true;
    nativeBuildInputs = [nerd-font-patcher python];

    buildPhase = ''
      runHook preBuild

      mkdir source patched
      for style in Regular Medium Bold Italic MediumItalic BoldItalic; do
        cp ${openmono}/share/fonts/truetype/OpenMono-$style.ttf source/
        chmod u+w source/OpenMono-$style.ttf
        case "$style" in
          Medium) symbols=Regular ;;
          MediumItalic) symbols=Italic ;;
          *) symbols=$style ;;
        esac
        # Keep native weight outlines; copy only missing upstream Nerd symbols.
        # --mono also narrows existing double-width symbols, not just icons.
        nerd-font-patcher --mono --careful --quiet \
          --custom ${openmono}/share/fonts/truetype/OpenMonoNerd-$symbols.ttf \
          --outputdir patched source/OpenMono-$style.ttf > patch-$style.log 2>&1 || {
            cat patch-$style.log
            exit 1
          }
      done

      runHook postBuild
    '';

    installPhase = ''
      runHook preInstall

      mkdir -p "$out/share/fonts/truetype" "$out/share/doc/openmono-nerd"
      install -m444 patched/*.ttf "$out/share/fonts/truetype/"
      cp -R ${openmono}/share/doc/openmono/. "$out/share/doc/openmono-nerd/"

      runHook postInstall
    '';

    doInstallCheck = true;
    installCheckPhase = ''
      runHook preInstallCheck
      python ${./openmono-nerd-test.py} "$out/share/fonts/truetype"
      runHook postInstallCheck
    '';

    meta = {
      description = "OpenMono Nerd Font Mono with native Medium and single-cell symbols";
      homepage = "https://openmono.com";
      license = lib.licenses.ofl;
      platforms = lib.platforms.all;
    };
  }
