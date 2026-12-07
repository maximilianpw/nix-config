# Hjem's nix-darwin module always runs a `link-nix-apps` launch agent that
# symlinks every app in the per-user profile into ~/Applications/Nix User Apps.
# Spotlight and Launchpad skip symlinked bundles, so Home Manager's copyApps
# also copies them into ~/Applications/Home Manager Apps, which they index.
# linkApps stays off: it would only add more symlinks, and copyApps asserts
# against it. Another module overriding either fails evaluation as a
# conflicting definition.
#
# users/maxpw/files/managed-darwin holds macOS-only managed files, laid out like
# files/managed. Rectangle reads its JSON only through the app's manual import.
{
  currentSystemUser,
  lib,
  ...
}: let
  managedDarwin = ../../users/maxpw/files/managed-darwin;
in {
  home-manager.users.${currentSystemUser}.targets.darwin = {
    linkApps.enable = false;
    copyApps.enable = true;
  };

  hjem.users.${currentSystemUser}.files = lib.genAttrs (
    map (file: lib.removePrefix "${toString managedDarwin}/" (toString file)) (lib.filesystem.listFilesRecursive managedDarwin)
  ) (path: {source = managedDarwin + "/${path}";});
}
