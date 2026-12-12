{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  fontconfig,
  glib,
  libGL,
  libxkbcommon,
  vulkan-loader,
  wayland,
}:
stdenv.mkDerivation {
  pname = "crypt-mail";
  version = "0.0.0+dev23";

  # Pin the content-addressed target, not the moving dev channel redirect.
  src = fetchurl {
    url = "https://anoma.ly/release/crypt/files/8ddfc97c75fc8c6f078a2e94331d331dac8dd0c962eb9cf5cb1dd8c022a7d877/Crypt-linux-x64.deb";
    hash = "sha256-jd/JfHX8jG8Hii6UMx0zHayN0Mli65z1yx3YwCKn2Hc=";
  };

  nativeBuildInputs = [dpkg autoPatchelfHook];
  buildInputs = [stdenv.cc.cc.lib];
  # Rune loads its rendering and Wayland libraries at runtime.
  runtimeDependencies = map lib.getLib [fontconfig glib libGL libxkbcommon vulkan-loader wayland];

  dontUnpack = true;
  installPhase = ''
    runHook preInstall
    dpkg-deb -x "$src" .
    mv usr "$out"
    substituteInPlace "$out/share/applications/ly.anoma.inbox.desktop" \
      --replace-fail /usr/bin/inbox "$out/bin/inbox"
    runHook postInstall
  '';

  meta = {
    description = "Anomaly's local-first Crypt email client and inboxctl CLI";
    homepage = "https://anoma.ly/crypt/";
    mainProgram = "inbox";
    platforms = ["x86_64-linux"];
    license = lib.licenses.unfree;
  };
}
