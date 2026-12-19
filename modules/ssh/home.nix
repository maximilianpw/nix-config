{
  config,
  hostRecord,
  isDarwin,
  isLinuxDesktop,
  isWSL,
  lib,
  ...
}: let
  githubAuthenticationKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKSE4irNaEh8R1RxL0/839aKlA9KgdKIZl/uKgGCvMzs GitHub Authentication Key";
  tangledAuthenticationKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIM4xy5IWt14veDapI6xSp3vjTHnDFl7yG1Ml5AwZU8+k Tangled Authentication Key";
  useOnePasswordGitKeys = isDarwin || isLinuxDesktop;
  # Headless NixOS only has the GitHub key declared in modules/ssh/nixos.nix.
  useSopsGithubSshKey = !useOnePasswordGitKeys && !isWSL;
  onePasswordGitHost = host: key: {
    HostName = host;
    User = "git";
    # Linux 1Password serves this path natively; Darwin links it below.
    IdentityAgent = "%d/.1password/agent.sock";
    IdentityFile = "~/.ssh/${key}-authentication_ed25519.pub";
    IdentitiesOnly = "yes";
    AddKeysToAgent = "no";
  };
in {
  home = {
    activation.ensureOnePasswordAgentSymlink = lib.mkIf isDarwin (lib.hm.dag.entryBefore ["checkLinkTargets"] ''
      agent_dir="${config.home.homeDirectory}/.1password"
      agent_target="${config.home.homeDirectory}/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"

      mkdir -p "$agent_dir"
      ln -sfn "$agent_target" "$agent_dir/agent.sock"
    '');

    file = lib.mkMerge [
      (lib.mkIf useOnePasswordGitKeys {
        ".ssh/github-authentication_ed25519.pub".text = githubAuthenticationKey + "\n";
        ".ssh/tangled-authentication_ed25519.pub".text = tangledAuthenticationKey + "\n";
      })
      (lib.mkIf isDarwin {
        ".ssh/fleet_1password_ed25519.pub".text = hostRecord.client.key + "\n";
      })
    ];

    sessionVariables = lib.mkIf isDarwin {
      # See: https://github.com/NixOS/nixpkgs/issues/390751
      DISPLAY = "nixpkgs-390751";
      SSH_AUTH_SOCK = "${config.home.homeDirectory}/.1password/agent.sock";
    };
  };

  programs.ssh = {
    enable = true;
    # Keep SSH defaults explicit as Home Manager changes its implicit defaults.
    enableDefaultConfig = false;
    includes = lib.optionals isDarwin ["~/.orbstack/ssh/config"];
    settings = lib.mkMerge [
      (lib.mkIf useOnePasswordGitKeys {
        "github.com" = onePasswordGitHost "github.com" "github";
        "tangled.org" = onePasswordGitHost "tangled.org" "tangled";
      })
      (lib.mkIf useSopsGithubSshKey {
        "github.com" = {
          HostName = "github.com";
          User = "git";
          IdentityFile = "/run/secrets/github-ssh-private-key";
          IdentitiesOnly = "yes";
          AddKeysToAgent = "no";
        };
      })
    ];
  };
}
