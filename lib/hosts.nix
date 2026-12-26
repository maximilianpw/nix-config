# Canonical host data. lib/inventory.nix applies defaults, derives capabilities,
# validates types, and rejects unknown fields before consumers see these records.
{
  kim = {
    system = "x86_64-linux";
    user = "maxpw";
    os = "nixos";
    hardwareModules = [
      "common-cpu-amd"
      "common-pc-ssd"
    ];
    role = "nixos-homelab";
    longRunningAgents = true;
    client = {
      key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIMXaaYJcFFLXio9Tzt+QxnkSYrpgGJGDOoJyAp8Rhjmh fleet kim";
      tailscaleIps = [
        "100.76.56.97"
        "fd7a:115c:a1e0::2a01:3881"
      ];
      identityFile = ".ssh/fleet_ed25519";
    };
    aliases = [
      "main-pc"
      "main"
      "desktop"
    ];
    t3codePort = 51000;
    atuinSync = true;
    # Cross-checked against the host's public key, ssh-keyscan over
    # Tailscale, and the existing known_hosts entry on 2026-07-09.
    hostKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIO9tCTFAEd4W4eywYE3GJuYSh4mVbtImMtXIjQ3IIuhO";
  };

  # Framework Laptop 13 Pro (Intel Core Ultra Series 3, 32 GB).
  harry = {
    system = "x86_64-linux";
    user = "maxpw";
    os = "nixos";
    linuxDesktop = true;
    lockScreen = true;
    hardwareModules = ["framework-intel-core-ultra-series3"];
    role = "nixos-laptop";
    longRunningAgents = false;
    client = {
      key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAICH+I941Ogza4D+Zk0S+tESrjwnJsofKXfKCBa+hkji9 fleet harry";
      tailscaleIps = [
        "100.104.46.46"
        "fd7a:115c:a1e0::8b29:2e2f"
      ];
      identityFile = ".ssh/fleet_ed25519";
    };
    # From the local root-owned SSH host public key on Harry.
    hostKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAbXdZg4h7j3cLpyzxsh+f+pZF8LGasxa8WXktlFUWVx";
    aliases = [
      "harrier"
      "laptop"
    ];
    atuinSync = true;
  };

  cuno = {
    system = "x86_64-linux";
    user = "maxpw";
    os = "nixos-wsl";
    role = "nixos-wsl";
    longRunningAgents = false;
    client = {
      key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIOinLhZnvu31GSgtWlvfBajG8EXZw70ZtkUEURyiSRLm wsl-to-main-pc";
      tailscaleIps = [
        "100.91.91.50"
        "fd7a:115c:a1e0::2d29:5b33"
      ];
      identityFile = ".ssh/id_ed25519";
    };
    # Cross-checked against the host's public key and ssh-keyscan over
    # Tailscale on 2026-12-26.
    hostKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIKfdBcSQ5HhLcngpgZ4GNL5JR5Op02i7RQzW8LG64Uac";
    aliases = ["wsl"];
  };

  joyce = {
    system = "aarch64-darwin";
    user = "max-vev";
    os = "darwin";
    role = "darwin-workstation";
    repoRoots = ["~/local"];
    longRunningAgents = false;
    client = {
      key = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIB3qKWMhvPDxIo8U2S7VpC7eGtF5LATuGQ05gSlXmu+4 Kim SSH";
      tailscaleIps = [
        "100.82.28.19"
        "fd7a:115c:a1e0::de01:1c2b"
      ];
      identityFile = ".ssh/fleet_1password_ed25519.pub";
      identityAgent = "%d/.1password/agent.sock";
    };
    # Cross-checked against the host's public key and ssh-keyscan over
    # Tailscale on 2026-07-25.
    hostKey = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIFiHFQW6b4qbruaHM9f4rXus/BAvYQUboN95vFG5FIKI";
    aliases = [
      "macbook"
      "mac"
    ];
    atuinSync = true;
    tunnels = [
      {
        host = "kim";
        localPort = 3000;
        remotePort = 3000;
      }
      {
        host = "kim";
        localPort = 5173;
        remotePort = 5173;
      }
    ];
  };
}
