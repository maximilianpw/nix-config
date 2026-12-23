{
  config,
  pkgs,
  lib,
  ...
}: {
  imports = [
    ./hardware/kim.nix
    ../homelab
  ];

  networking = {
    hostName = "kim";

    # Wake-on-LAN on the Realtek RTL8125, so the box can be powered back up
    # remotely after a manual shutdown.
    interfaces.enp194s0.wakeOnLan.enable = true;

    # services.rex.loginServer's tailnet listener.
    firewall.interfaces.tailscale0.allowedTCPPorts = [7297];
  };

  # schedutil idles low under amd_pstate=guided but still clocks up for nix
  # builds and long-running agents; powersave would pin the box to min freq.
  powerManagement.cpuFreqGovernor = lib.mkDefault "schedutil";

  boot = {
    kernelModules = ["amd_pmc"];
    # Ethernet-only box: drop the AX200 Wi-Fi and Bluetooth radios; the AX200
    # was the source of the old iwlwifi power-save workarounds.
    blacklistedKernelModules = ["iwlwifi" "btusb"];
    kernelParams = [
      "amd_pstate=guided"
    ];
    loader = {
      systemd-boot.enable = lib.mkDefault true;
      efi.canTouchEfiVariables = lib.mkDefault true;
      grub.enable = lib.mkDefault false;
    };
  };

  systemd = {
    # Always-on server: avoid accidental suspend or hibernation.
    sleep.settings.Sleep = {
      AllowSuspend = "no";
      AllowHibernation = "no";
      AllowHybridSleep = "no";
      AllowSuspendThenHibernate = "no";
    };

    # Stop metadata refresh with the daemon during a switch so an old
    # fwupdmgr cannot connect to the newly upgraded daemon.
    services.fwupd-refresh = {
      partOf = ["fwupd.service"];
      after = ["fwupd.service"];
    };
    timers.fwupd-refresh = {
      partOf = ["fwupd.service"];
      wantedBy = ["fwupd.service"];
    };

    # tailscaled reports ready before it has addresses, and Rex exits when its
    # tailnet:// listener finds none, which fails any switch that restarts
    # tailscaled. Stay below the 90s start timeout so the wait reports itself.
    services.rex-login-server.serviceConfig.ExecStartPre = "${lib.getExe config.services.tailscale.package} wait --timeout=60s";

    # Hardware watchdog (SP5100 TCO): auto-reboot if the kernel hard-hangs,
    # instead of staying down until someone walks over to the box.
    settings.Manager = {
      RuntimeWatchdogSec = "30s";
      RebootWatchdogSec = "10m";
    };
  };

  hardware.bluetooth.enable = lib.mkDefault false;

  # Container stack for dev databases and ad-hoc services.
  virtualisation.docker.enable = true;
  users.users.maxpw.extraGroups = lib.mkAfter ["docker"];

  # Keep the stateVersion at the initial install release; don't bump later.
  system.stateVersion = lib.mkDefault "24.05";

  # Start user services (including t3code) at boot instead of first SSH login.
  users.users.maxpw.linger = true;

  services = {
    amp-orb-provider.enable = true;

    # Keep the Tailscale/MagicDNS identity aligned with the system hostname.
    tailscale.extraSetFlags = ["--hostname=kim"];

    # Rex for Mac reaches this as http://kim.<tailnet>:7297 and runs as maxpw.
    # A direct tailnet listener rather than Serve: homelab/tailscale-serve/default.nix
    # owns this host's Serve configuration and only proxies loopback HTTP.
    rex.loginServer = {
      enable = true;
      accounts.maxpw.principals = ["tailscale:maximilianpw@github"];
      extraListen = ["tailnet://:7297"];
    };

    # Firmware updates are still useful on a headless box.
    fwupd.enable = true;

    # Weekly TRIM; matters more than usual for the DRAM-less Micron 2550s.
    fstrim.enable = true;

    # SMART monitoring for both NVMe drives.
    smartd.enable = true;
  };

  environment.systemPackages = [
    pkgs.cachix
    pkgs.ethtool
    pkgs.hdparm
    # Verify Jellyfin's VA-API codec support as the service identity.
    pkgs.libva-utils
    pkgs.lm_sensors
    pkgs.nvme-cli
    pkgs.pciutils
    pkgs.smartmontools
    pkgs.usbutils
  ];
}
