{
  inputs,
  pkgs,
  isDarwin,
  isLinuxDesktop,
  osConfig,
  lib,
  ...
}: let
  # Hosts without the 1Password desktop agent (Kim, WSL) keep GPG signing.
  useOnePassword = isDarwin || isLinuxDesktop;
in {
  imports = [inputs.tangled.homeManagerModules.cli];

  home.packages = [pkgs.hunkdiff];
  programs = {
    gh.enable = true;
    tangled.enable = true;
    lazygit.enable = true;
    mergiraf = {
      enable = true;
      enableGitIntegration = true;
      enableJujutsuIntegration = true;
    };
    git = {
      enable = true;
      lfs.enable = true;
      includes = [{path = "~/.config/git/local";}];
      signing =
        {signByDefault = true;}
        // (
          if useOnePassword
          then {
            format = "ssh";
            key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOmu6frsv/nqaFGf7ynOwBX743wuhiNhf1pXxHeSIk0o";
            signer =
              if isDarwin
              then "/Applications/1Password.app/Contents/MacOS/op-ssh-sign"
              else "${osConfig.programs._1password-gui.package}/bin/op-ssh-sign";
          }
          else {
            format = "openpgp";
            key = "992CF94F12CF7405147D81FD4AB37B87F45FAC60";
          }
        );
      settings = {
        user = {
          name = "Maximilian PINDER-WHITE";
          email = "mpinderwhite@proton.me";
        };
        alias = {
          cleanup = "!git branch --merged | grep -E -v '\\*|master|develop' | xargs -n 1 -r git branch -d";
          prettylog = "log --graph --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(r) %C(bold blue)<%an>%Creset' --abbrev-commit --date=relative";
          root = "rev-parse --show-toplevel";
        };
        core.pager = "hunk pager";
        core.askPass = ""; # needs to be empty to use terminal for ask pass
        # Avoid plaintext ~/.git-credentials: macOS Keychain on Darwin,
        # in-memory cache (1h) elsewhere. SSH auth goes through 1Password.
        credential.helper =
          if isDarwin
          then "osxkeychain"
          else "cache --timeout=3600";
        branch = {
          autosetuprebase = "always";
          sort = "-committerdate";
        };
        column.ui = "auto";
        color.ui = true;
        fetch = {
          prune = true;
          writeCommitGraph = true;
        };
        github.user = "maximilianpw";
        init.defaultBranch = "main";
        push = {
          default = "tracking";
          autoSetupRemote = true;
          # Additional protection for force-with-lease, not permission to force push.
          useForceIfIncludes = true;
        };
        pull.rebase = false;
        rebase.updateRefs = true;
        rebase.missingCommitsCheck = "error";
        diff = {
          colorMoved = "dimmed-zebra";
          colorMovedWS = "allow-indentation-change";
        };
        rerere.enabled = true;
        # Bootstrap clones over HTTPS; push over SSH, which these hosts
        # authenticate through the 1Password agent (modules/security/ssh/home.nix).
        url = lib.mkIf useOnePassword {
          "git@github.com:".pushInsteadOf = "https://github.com/";
        };
      };
      ignores = [
        "**/.claude/settings.local.json"
        "**/CLAUDE.local.md"
      ];
    };
  };
}
