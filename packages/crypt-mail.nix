{
  lib,
  stdenv,
  fetchurl,
  dpkg,
  autoPatchelfHook,
  dbus,
  fontconfig,
  freetype,
  glib,
  harfbuzz,
  libGL,
  libxcb,
  libxkbcommon,
  openssl,
  sqlite,
  vulkan-loader,
  wayland,
}:
stdenv.mkDerivation {
  pname = "crypt-mail";
  version = "0.3.1";

  # Pin the content-addressed target, not the moving stable channel redirect.
  src = fetchurl {
    url = "https://anoma.ly/release/crypt/files/a3a5c820e4b96d64f42fd781f0b825e29f920c4d7913ace98cc7250936b58abf/Crypt-linux-x64.deb";
    hash = "sha256-o6XIIOS5bWT0L9eB8Lgl4p+SDE15E6zpjMclCTa1ir8=";
  };

  nativeBuildInputs = [dpkg autoPatchelfHook];
  buildInputs = [
    stdenv.cc.cc.lib
    dbus
    fontconfig
    freetype
    harfbuzz
    libxcb
    libxkbcommon
    openssl
    sqlite
    wayland
  ];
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

  doInstallCheck = true;
  installCheckPhase = ''
    runHook preInstallCheck
    "$out/bin/inbox" --version
    "$out/bin/inboxctl" --help >/dev/null
    runHook postInstallCheck
  '';

  meta = {
    description = "Anomaly's local-first Crypt email client and inboxctl CLI";
    homepage = "https://anoma.ly/crypt/";
    mainProgram = "inbox";
    platforms = ["x86_64-linux"];
    license = lib.licenses.unfree;
  };
}
