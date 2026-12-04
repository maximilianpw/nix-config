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
    # Enrol after install: generate ~/.ssh/fleet_ed25519 on harry, then add
    # its public key and Tailscale addresses here (BOOTSTRAP.md).
    client = null;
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
    # Enrol after `tailscale up` inside WSL and key generation; Fleet surfaces
    # this null explicitly instead of pretending outbound access is available.
    client = null;
    aliases = ["wsl"];
  };

  joyce = {
    system = "aarch64-darwin";
    user = "max-vev";
    os = "darwin";
    role = "darwin-workstation";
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
