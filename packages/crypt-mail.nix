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
  version = "0.0.0+dev43";

  # Pin the content-addressed target, not the moving dev channel redirect.
  src = fetchurl {
    url = "https://anoma.ly/release/crypt/files/47ef6023ee745ce9aeffdd07ab8b50f46237d855c78af607dee948a3428892f9/Crypt-linux-x64.deb";
    hash = "sha256-R+9gI+50XOmu/90Hq4tQ9GI32FXHivYH3ulIo0KIkvk=";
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

  meta = {
    description = "Anomaly's local-first Crypt email client and inboxctl CLI";
    homepage = "https://anoma.ly/crypt/";
    mainProgram = "inbox";
    platforms = ["x86_64-linux"];
    license = lib.licenses.unfree;
  };
}
