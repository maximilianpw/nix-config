{
  config,
  homelab,
  lib,
  ...
}: {
  custom.backup.applicationVersions.homelab-mcp = config.services.homelab-mcp.package.version;

  sops.secrets.homelab-mcp-access-token = {
    sopsFile = ../secrets/homelab-mcp.yaml;
    restartUnits = ["homelab-mcp.service"];
  };

  sops.secrets.media-mcp-actual-password = {
    sopsFile = ../secrets/media-mcp.yaml;
    restartUnits = ["homelab-mcp.service"];
  };

  # systemd 260.4 fails to deserialize LoadCredential paths containing spaces.
  # A root-only alias avoids that bug without copying Plex's mutable credentials.
  systemd.tmpfiles.settings."10-homelab-mcp-credentials" = {
    "/run/homelab-mcp-credentials".d = {
      user = "root";
      group = "root";
      mode = "0700";
    };
    "/run/homelab-mcp-credentials/plex-preferences.xml"."L+".argument = "/var/lib/plex/Plex Media Server/Preferences.xml";
  };

  services.homelab-mcp = {
    enable = true;
    inherit (homelab.services.homelab-mcp.endpoint) port;
    credentials = {
      mcp-access-token = config.sops.secrets.homelab-mcp-access-token.path;
      "sonarr-config.xml" = "/var/lib/sonarr/.config/NzbDrone/config.xml";
      "radarr-config.xml" = "/var/lib/radarr/.config/Radarr/config.xml";
      "lidarr-config.xml" = "/var/lib/lidarr/.config/Lidarr/config.xml";
      "prowlarr-config.xml" = "/var/lib/prowlarr/config.xml";
      "seerr-settings.json" = "/var/lib/jellyseerr/config/settings.json";
      "plex-preferences.xml" = "/run/homelab-mcp-credentials/plex-preferences.xml";
      actual-password = config.sops.secrets.media-mcp-actual-password.path;
    };
  };

  systemd.services.homelab-mcp = {
    after = ["sops-nix.service" "sonarr.service" "radarr.service" "lidarr.service" "prowlarr.service" "seerr.service" "plex.service" "actual.service"];
    environment.ACTUAL_URL = homelab.loopbackUrl homelab.services.actual.endpoint.port;
    # The module gives up after five quick failures. Here a missing credential file can still
    # appear by itself: Plex writes its preferences only after its own first start.
    startLimitIntervalSec = lib.mkForce 0;
    serviceConfig.RestartSec = lib.mkForce 5;
  };
}
