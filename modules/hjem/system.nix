# users/maxpw/files/managed is linked by Hjem from the store: rebuild to apply.
# managed-darwin and managed-linux-desktop add files for those hosts only.
# users/maxpw/files/editable is linked out of store to the checkout (edits apply
# live) by Home Manager; each destination has exactly one owner.
#
# Hjem owns individual files, never whole directories: several of these apps
# write state, logs or sockets beside their config.
# Handoff and hazards are described in tests/hjem-lifecycle-fixture.sh.
{
  config,
  currentSystemUser,
  isDarwin,
  isLinuxDesktop,
  lib,
  pkgs,
  ...
}: let
  home = config.users.users.${currentSystemUser}.home;

  # Every managed file is deployed at the same $HOME-relative path, except
  # tests that live beside the code they cover.
  filesIn = tree:
    lib.genAttrs (
      builtins.filter (path: !(lib.hasSuffix ".test.mjs" path || lib.hasSuffix "-test.sh" path)) (
        map (file: lib.removePrefix "${toString tree}/" (toString file)) (lib.filesystem.listFilesRecursive tree)
      )
    ) (path: {source = tree + "/${path}";} // lib.optionalAttrs (isCopied path) copied);

  # Amp discovers plugins by scanning its plugin directory, so copy them as
  # real files; everything else is a read-only link into the store.
  isCopied = lib.hasPrefix ".config/amp/plugins/";
  copied = {
    type = "copy";
    permissions = "644";
  };

  hmTargets = map (file: file.target) (builtins.filter (file: file.enable) (builtins.attrValues config.home-manager.users.${currentSystemUser}.home.file));
  hjemTargets = builtins.attrNames config.hjem.users.${currentSystemUser}.files;
in {
  # One owner per destination: Home Manager (including the editable links in
  # modules/agents/agent-tools/home.nix and modules/agents/plannotator.nix) must not
  # also manage a path Hjem links.
  assertions = [
    {
      assertion = lib.intersectLists hmTargets hjemTargets == [];
      message = "Paths owned by both Hjem and Home Manager: ${toString (lib.intersectLists hmTargets hjemTargets)}";
    }
  ];

  hjem.users.${currentSystemUser} = {
    enable = true;
    directory = home;
    # Unmanaged files at a target are moved to `.backup-<name>`; never clobber.
    clobberFiles = false;

    files =
      filesIn ../../users/maxpw/files/managed
      // lib.optionalAttrs isDarwin (filesIn ../../users/maxpw/files/managed-darwin)
      // lib.optionalAttrs isLinuxDesktop (filesIn ../../users/maxpw/files/managed-linux-desktop)
      // {
        # From the CLI's own source, so plugin and CLI always match.
        ".config/amp/plugins/plannotator.ts" = {source = "${pkgs.plannotator.src}/apps/amp-plugin/plannotator.ts";} // copied;
      };
  };
}
