{lib, ...}: {
  wsl = {
    enable = true;
    defaultUser = "maxpw";
    startMenuLaunchers = true;
    wslConf.automount.root = "/mnt";
  };

  networking.hostName = "cuno";

  virtualisation.docker.enable = true;
  users.users.maxpw = {
    extraGroups = ["docker"];
    # Keep the Rex server up without a login session.
    linger = true;
  };

  system.stateVersion = lib.mkDefault "24.05";
}
