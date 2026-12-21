{
  config,
  homelab,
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
  gitIdentity = key:
    {
      IdentitiesOnly = "yes";
      AddKeysToAgent = "no";
    }
    // (
      if useOnePasswordGitKeys
      then {
        IdentityAgent = "%d/.1password/agent.sock";
        IdentityFile = "~/.ssh/${key}-authentication_ed25519.pub";
      }
      else {
        IdentityFile = "/run/secrets/${key}-ssh-private-key";
      }
    );
  tangled = gitIdentity "tangled" // {User = "maximilian.pw";};
  knot = homelab.publicEndpoints.knot.host;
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
    settings = lib.mkIf (!isWSL) {
      "github.com" = gitIdentity "github" // {User = "git";};
      "tangled.org" = tangled;
      ${knot} = lib.mkIf (!isDarwin) (tangled
        // {
          # The knot serves SSH on loopback only, not through the public HTTP tunnel.
          HostName = "127.0.0.1";
          HostKeyAlias = knot;
          Port = homelab.knotSsh.port;
        }
        // lib.optionalAttrs isLinuxDesktop {ProxyJump = homelab.knotSsh.jumpHost;});
    };
  };
}
