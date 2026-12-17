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
  version = "0.0.0+dev26";

  # Pin the content-addressed target, not the moving dev channel redirect.
  src = fetchurl {
    url = "https://anoma.ly/release/crypt/files/9efccd3c658957f5f2b495a9552dec12fb441a5329ac6f3fd03ac9cf0525c189/Crypt-linux-x64.deb";
    hash = "sha256-nvzNPGWJV/XytJWpVS3sEvtEGlMprG8/0DrJzwUlwYk=";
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
