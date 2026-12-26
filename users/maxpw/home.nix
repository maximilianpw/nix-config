# Home Manager base for every host. Profiles add their platform's modules
# through home-manager.sharedModules; files/ holds the dotfiles (managed/ is
# linked from the store by Hjem, editable/ out of store by Home Manager).
{
  config,
  lib,
  ...
}: {
  imports = [
    ../../modules/agents/agent-tools/home.nix
    ../../modules/agents/cliproxyapi/home.nix
    ../../modules/terminal/custom-scripts/home.nix
    ../../modules/security/deadbolt/home.nix
    ../../modules/terminal/dev-tools.nix
    ../../modules/fleet/home.nix
    ../../modules/terminal/git.nix
    ../../modules/security/gpg.nix
    ../../modules/terminal/jujutsu.nix
    ../../modules/morning-report/home.nix
    ../../modules/terminal/neovim.nix
    ../../modules/agents/opencode-server.nix
    ../../modules/agents/plannotator.nix
    ../../modules/terminal/rex/home.nix
    ../../modules/terminal/shells/home.nix
    ../../modules/security/sops/home.nix
    ../../modules/security/ssh/home.nix
    ../../modules/agents/t3code/home.nix
    ../../modules/terminal/terminal-tools.nix
    ../../modules/terminal/tmux.nix
  ];

  _module.args.homeFiles = import ../../lib/home-files.nix {
    inherit lib;
    inherit (config.lib.file) mkOutOfStoreSymlink;
  };

  home = {
    stateVersion = "25.05";
    sessionPath = ["$HOME/.local/bin"];
    sessionVariables = {
      EDITOR = "nvim";
      VISUAL = "nvim";
    };
  };

  xdg.enable = true;

  # Home Manager turns fontconfig on by default; only desktop profiles
  # (modules/desktop/fonts.nix) want it.
  fonts.fontconfig.enable = lib.mkDefault false;
}
