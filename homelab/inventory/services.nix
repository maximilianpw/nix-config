# Data only. Validation, defaults, and all derived views live in
# homelab/inventory/schema.nix and homelab/inventory/default.nix.
{
  autobrr = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 7474;
    };
    state.paths = ["/var/lib/private/autobrr"];
    operations.units = ["autobrr.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#media-companions";
      acceptance = ["account-filters-and-download-client-connections-load"];
      secretOwners = ["mutable-state:/var/lib/private/autobrr"];
    };
    presentation = {
      group = "operations";
      title = "autobrr";
      icon = "autobrr.png";
      description = "Tracker release announcements";
      order = 74;
    };
  };

  cross-seed = {
    # v6 has a local API, not a dashboard. No probe until integrations exist.
    endpoint.port = 2468;
    state.paths = ["/var/lib/cross-seed"];
    storage.units = ["cross-seed.service"];
    operations.units = ["cross-seed.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#media-companions";
      acceptance = ["private-integrations-load-and-saved-matches-are-preserved"];
      secretOwners = ["mutable-state:/var/lib/cross-seed/integrations.json"];
    };
  };

  kometa = {
    state.paths = ["/var/lib/kometa"];
    operations.units = ["docker-kometa.service"];
    recovery = {
      versionPolicy = "restore-pinned-image-first";
      runbook = "docs/homelab-recovery.md#media-companions";
      acceptance = ["private-config-and-collection-state-load"];
      secretOwners = ["mutable-state:/var/lib/kometa/config.yml"];
    };
  };

  maintainerr = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 6246;
      monitorPath = "/api/health/ready";
    };
    state.paths = ["/var/lib/maintainerr"];
    operations.units = ["docker-maintainerr.service"];
    recovery = {
      versionPolicy = "restore-pinned-image-first";
      runbook = "docs/homelab-recovery.md#media-companions";
      acceptance = ["connections-and-rules-load-before-enabling-actions"];
      secretOwners = ["mutable-state:/var/lib/maintainerr"];
    };
    presentation = {
      group = "operations";
      title = "Maintainerr";
      icon = "maintainerr.png";
      description = "Media retention rules";
      order = 76;
    };
  };

  portfolio-tracker = {
    # Reached only through Executor (host networking), which holds the bearer token.
    endpoint = {
      authorizationOwner = "application";
      exposure = "local";
      port = 19014;
      monitorPath = "/health";
    };
    state.paths = ["/var/lib/portfolio-tracker"];
    backup.quiesce = [
      {
        unit = "portfolio-tracker-sync.timer";
        until = "archive";
      }
      {
        unit = "portfolio-tracker-sync.service";
        until = "archive";
      }
      {
        unit = "portfolio-tracker-api.service";
        until = "archive";
      }
    ];
    operations.units = [
      "portfolio-tracker-api.service"
      "portfolio-tracker-sync.service"
      "portfolio-tracker-sync.timer"
    ];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#portfolio-tracker";
      acceptance = [
        "sync-reconciles-both-accounts"
        "get-summary-through-executor-succeeds"
      ];
      secretOwners = [
        "sops:portfolio-tracker-token"
        "sops:portfolio-tracker-corrections"
        "mutable-state:/var/lib/portfolio-tracker/.pytr"
      ];
    };
  };

  recyclarr = {
    state.paths = ["/var/lib/recyclarr"];
    operations.units = ["recyclarr.timer" "recyclarr.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#media-companions";
      acceptance = ["sync-state-and-dedicated-trash-profiles-load"];
      secretOwners = ["mutable-state:sonarr-and-radarr-config.xml"];
    };
  };

  tdarr = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 8265;
    };
    state.paths = ["/var/lib/tdarr"];
    storage.units = ["docker-tdarr.service"];
    operations.units = ["docker-tdarr.service"];
    recovery = {
      versionPolicy = "restore-pinned-image-first";
      runbook = "docs/homelab-recovery.md#media-companions";
      acceptance = ["libraries-and-plugins-load-with-worker-paused"];
      secretOwners = ["mutable-state:/var/lib/tdarr/configs"];
    };
    presentation = {
      group = "operations";
      title = "Tdarr";
      icon = "tdarr.png";
      description = "Media health and transcoding";
      order = 78;
    };
  };

  unpackerr = {
    state.paths = ["/var/lib/unpackerr"];
    storage.units = ["unpackerr.service"];
    operations.units = ["unpackerr.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#media-companions";
      acceptance = ["manager-connections-load-and-original-archives-remain"];
      secretOwners = ["mutable-state:sonarr-radarr-and-lidarr-config.xml"];
    };
  };

  actual = {
    endpoint = {
      authorizationOwner = "application";
      exposure = "public";
      hostname = "actual.maximilian.pw";
      port = 19006;
      monitorPath = "/health";
    };
    state.paths = ["/var/lib/actual"];
    operations.units = ["actual.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#actual-budget";
      acceptance = [
        "server-password-authentication-succeeds"
        "representative-budget-syncs-and-opens"
      ];
      secretOwners = ["mutable-state:/var/lib/actual"];
    };
  };

  atuin = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 19007;
    };
    state.database = "atuin";
    backup.quiesce = [
      {
        unit = "atuin.service";
        until = "dump";
      }
    ];
    operations.units = ["atuin.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#atuin";
      acceptance = [
        "existing-account-login-succeeds"
        "encrypted-history-syncs-between-two-clients"
      ];
      secretOwners = [
        "mutable-state:atuin-database"
        "interactive:client-encryption-key-in-1password"
      ];
    };
  };

  bazarr = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 6767;
    };
    state.paths = ["/var/lib/bazarr"];
    storage.units = ["bazarr.service"];
    operations.units = ["bazarr.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#media-stack";
      acceptance = ["sonarr-radarr-providers-and-subtitle-history-load"];
      secretOwners = ["mutable-state:/var/lib/bazarr"];
    };
    presentation = {
      group = "operations";
      title = "Bazarr";
      icon = "bazarr.png";
      description = "Subtitle automation";
      order = 68;
    };
  };

  cliproxy = {
    endpoint = {
      authorizationOwner = "nginx-bearer-token";
      exposure = "public";
      hostname = "cliproxy.maximilian.pw";
      port = 19009;
      publicMonitorPath = "/healthz";
    };
    operations.units = [
      "cliproxyapi.service"
      "cliproxyapi-quota.service"
      "cliproxyapi-readiness-probe.service"
      "cliproxyapi-readiness-probe.timer"
      "nginx.service"
    ];
  };

  homelab-mcp = {
    endpoint.port = 19200;
    state.paths = ["/var/lib/private/homelab-mcp"];
    operations.units = ["homelab-mcp.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#homelab-mcp";
      acceptance = ["authenticated-stack-health-through-executor-succeeds"];
      secretOwners = ["sops:homelab-mcp-access-token" "mutable-state:/var/lib/private/homelab-mcp"];
    };
  };

  executor = {
    endpoint = {
      authorizationOwner = "executor";
      exposure = "public";
      hostname = "executor.maximilian.pw";
      port = 19005;
    };
    state.paths = ["/var/lib/executor-v2"];
    operations.units = ["docker-executor.service"];
    recovery = {
      versionPolicy = "restore-pinned-image-first";
      runbook = "docs/homelab-recovery.md#executor";
      acceptance = [
        "owner-can-sign-in"
        "configured-integration-tool-call-succeeds"
      ];
      secretOwners = ["mutable-state:/var/lib/executor-v2"];
    };
  };

  food-tracker = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 19015;
      monitorPath = "/health";
    };
    state.paths = ["/var/lib/food-tracker"];
    backup.quiesce = [
      {
        unit = "food-tracker.service";
        until = "archive";
      }
    ];
    operations.units = ["food-tracker.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#foodlog";
      acceptance = ["kitchen-recipes-and-diary-load"];
      secretOwners = ["mutable-state:/var/lib/food-tracker"];
    };
    presentation = {
      group = "applications";
      title = "Foodlog";
      icon = "mdi-food-apple-outline";
      description = "Kitchen and food journal";
      order = 46;
    };
  };

  grafana = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 19004;
      monitorPath = "/api/health";
    };
    state.disposable = true;
    operations.units = ["grafana.service"];
    recovery = {
      versionPolicy = "rebuild-from-archived-revision";
      runbook = "docs/homelab-recovery.md#grafana-and-prometheus";
      acceptance = ["provisioned-dashboard-and-datasource-load"];
      secretOwners = ["disposable-generated:/var/lib/grafana/secret_key"];
    };
    presentation = {
      group = "operations";
      title = "Grafana";
      icon = "grafana.png";
      description = "Kim health and history";
      order = 10;
    };
  };

  # Tempo stores Determinate Nix traces for Grafana. Only its OTLP/HTTP
  # receiver is served on the tailnet (otlp.<tailnet>), so joyce's daemon can
  # export to it; the query API stays on loopback, and its /ready route is the
  # probe because the receiver has no health route.
  tempo = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      tailnetName = "otlp";
      port = 4318;
      monitorPort = 3200;
      monitorPath = "/ready";
    };
    state.disposable = true;
    operations.units = ["tempo.service"];
    recovery = {
      versionPolicy = "rebuild-from-archived-revision";
      runbook = "docs/homelab-recovery.md#grafana-and-prometheus";
      acceptance = ["nix-dashboard-and-tempo-datasource-load"];
    };
  };

  homeassistant = {
    endpoint = {
      authorizationOwner = "application";
      exposure = "public";
      hostname = "homeassistant.maximilian.pw";
      port = 19123;
    };
    state = {
      paths = ["/var/lib/hass"];
      database = "hass";
    };
    backup = {
      strategy = "archive-transform";
      artifacts = ["/var/backup/home-assistant/config.tar"];
      transformedPaths = ["/var/lib/hass"];
      quiesce = [
        {
          unit = "home-assistant.service";
          until = "dump";
        }
      ];
    };
    operations.units = ["home-assistant.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#home-assistant";
      acceptance = [
        "configuration-and-recorder-load"
        "harmless-automation-runs"
      ];
      secretOwners = ["mutable-state:/var/lib/hass"];
    };
    presentation = {
      group = "applications";
      title = "Home Assistant";
      icon = "home-assistant.png";
      description = "Smart home";
      order = 10;
    };
  };

  homelab = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 19082;
    };
    operations.units = ["homepage-dashboard.service"];
  };

  immich = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 2283;
      monitorPath = "/api/server/ping";
    };
    state = {
      paths = ["/srv/immich"];
      database = "immich";
    };
    backup.quiesce = [
      {
        unit = "immich-server.service";
        until = "archive";
      }
    ];
    storage.units = ["immich-server.service"];
    operations.units = [
      "immich-machine-learning.service"
      "immich-server.service"
    ];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#immich";
      acceptance = [
        "database-and-storage-integrity-pass"
        "representative-original-thumbnail-and-video-open"
        "mobile-upload-and-search-pass"
      ];
      secretOwners = ["mutable-state:immich-database"];
    };
    presentation = {
      group = "applications";
      title = "Immich";
      icon = "immich.png";
      description = "Private photo library";
      order = 60;
    };
  };

  jellyfin = {
    endpoint = {
      authorizationOwner = "application";
      # Jellyfin listens on every interface; Kim's firewall admits it on none.
      bindScope = "host";
      exposure = "public";
      hostname = "jellyfin.maximilian.pw";
      port = 8096;
      monitorPath = "/health";
    };
    state.paths = ["/var/lib/jellyfin"];
    storage.units = ["jellyfin.service"];
    operations.units = ["jellyfin.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#media-stack";
      acceptance = [
        "libraries-users-and-watch-state-load"
        "representative-direct-play-and-transcode-pass"
      ];
      secretOwners = ["mutable-state:/var/lib/jellyfin"];
    };
    presentation = {
      group = "applications";
      title = "Jellyfin";
      icon = "jellyfin.png";
      description = "Private movies and television";
      order = 70;
    };
  };

  plex = {
    endpoint = {
      authorizationOwner = "application";
      # Plex listens on every interface; Kim's firewall admits it on none.
      bindScope = "host";
      exposure = "public";
      hostname = "plex.maximilian.pw";
      port = 32400;
      monitorPath = "/identity";
    };
    state.paths = ["/var/lib/plex"];
    storage.units = ["plex.service"];
    operations.units = ["plex.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#media-stack";
      acceptance = [
        "libraries-users-and-watch-state-load"
        "representative-direct-play-and-transcode-pass"
      ];
      secretOwners = ["mutable-state:/var/lib/plex"];
    };
    presentation = {
      group = "applications";
      title = "Plex";
      icon = "plex.png";
      description = "Movies and television (Plex)";
      order = 71;
    };
  };

  kuma = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 19001;
      monitorPath = "/dashboard";
    };
    state = {
      # DynamicUser StateDirectory data lives below /var/lib/private; the
      # /var/lib/uptime-kuma compatibility path is only a symlink.
      paths = ["/var/lib/private/uptime-kuma"];
    };
    operations.units = ["uptime-kuma.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#uptime-kuma";
      acceptance = [
        "monitor-count-and-history-match"
        "notification-test-delivered"
      ];
      secretOwners = ["mutable-state:/var/lib/private/uptime-kuma"];
    };
    presentation = {
      group = "operations";
      title = "Uptime Kuma";
      icon = "uptime-kuma.png";
      description = "Endpoint availability";
      order = 20;
    };
  };

  leerr = {
    endpoint = {
      authorizationOwner = "application";
      exposure = "public";
      hostname = "leerr.maximilian.pw";
      port = 19008;
      monitorPath = "/health";
    };
    state.paths = ["/var/lib/leerr"];
    operations.units = ["leerr.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#leerr";
      acceptance = [
        "sqlite-integrity-and-account-login-pass"
        "per-user-plex-library-loads-without-fixtures"
      ];
      secretOwners = [
        "sops:leerr-encryption-key"
        "mutable-state:/var/lib/leerr"
      ];
    };
  };

  lidarr = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 8686;
      monitorPath = "/ping";
    };
    state.paths = ["/var/lib/lidarr/.config/Lidarr"];
    storage.units = ["lidarr.service"];
    operations.units = ["lidarr.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#media-stack";
      acceptance = ["music-root-download-client-and-history-load"];
      secretOwners = ["mutable-state:/var/lib/lidarr/.config/Lidarr"];
    };
    presentation = {
      group = "operations";
      title = "Lidarr";
      icon = "lidarr.png";
      description = "Music automation";
      order = 65;
    };
  };

  miniflux = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 19002;
    };
    state.database = "miniflux";
    backup.quiesce = [
      {
        unit = "miniflux.service";
        until = "dump";
      }
    ];
    operations.units = ["miniflux.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#miniflux";
      acceptance = ["login-feed-and-preference-state-load"];
      secretOwners = ["sops:miniflux-admin-credentials"];
    };
    presentation = {
      group = "applications";
      title = "Miniflux";
      icon = "miniflux.png";
      description = "Focused RSS reading";
      order = 40;
    };
  };

  nextcloud = {
    endpoint = {
      authorizationOwner = "application";
      exposure = "public";
      hostname = "nextcloud.maximilian.pw";
      port = 19080;
      monitorPath = "/status.php";
    };
    state = {
      paths = ["/srv/nextcloud"];
      database = "nextcloud";
    };
    backup = {
      quiesce = [
        {
          unit = "nextcloud-update-store-apps.timer";
          until = "archive";
        }
        {
          unit = "nextcloud-cron.timer";
          until = "archive";
        }
        {
          unit = "nextcloud-cron.service";
          until = "archive";
        }
        {
          unit = "phpfpm-nextcloud.service";
          until = "archive";
        }
      ];
    };
    storage = {
      units = [
        "nextcloud-cron.service"
        "nextcloud-setup.service"
        "nextcloud-update-db.service"
        "nextcloud-update-store-apps.service"
        "phpfpm-nextcloud.service"
      ];
    };
    operations.units = [
      "nextcloud-cron.service"
      "nextcloud-cron.timer"
      "nextcloud-update-store-apps.service"
      "nextcloud-update-store-apps.timer"
      "nginx.service"
      "phpfpm-nextcloud.service"
    ];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#nextcloud";
      acceptance = [
        "representative-files-open"
        "calendar-data-loads"
        "occ-status-and-app-ownership-pass"
      ];
      secretOwners = ["mutable-state:/srv/nextcloud"];
    };
    presentation = {
      group = "applications";
      title = "Nextcloud";
      icon = "nextcloud.png";
      description = "Files, calendar, and sync";
      order = 20;
    };
  };

  opencode = {
    endpoint = {
      # The server requires its password or a one-time pairing link
      # (`opencode pair --url https://opencode.liger-shilling.ts.net`).
      authorizationOwner = "application";
      exposure = "tailnet";
      # OpenCode's own default service port; the CLI looks for it here.
      port = 49374;
      monitorPath = "/";
    };
    # Sessions in ~/.local/share/opencode are not backed up yet; they are
    # treated as disposable working history rather than recovery data.
    operations = {
      units = [];
      monitorException = "OpenCode is a user service; endpoint monitoring owns its availability.";
    };
    presentation = {
      group = "operations";
      title = "OpenCode";
      icon = "mdi-console";
      description = "Remote AI coding";
      order = 41;
    };
  };

  paperless = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 28981;
      monitorPath = "/accounts/login/";
    };
    state = {
      paths = [
        "/srv/paperless/consume"
        "/srv/paperless/media"
      ];
      database = "paperless";
    };
    backup = {
      strategy = "application-export";
      artifacts = ["/srv/paperless/export"];
      quiesce = [
        {
          unit = "paperless-scheduler.service";
          until = "archive";
        }
        {
          unit = "paperless-web.service";
          until = "archive";
        }
        {
          unit = "paperless-consumer.service";
          until = "archive";
        }
        {
          unit = "paperless-task-queue.service";
          until = "archive";
        }
      ];
    };
    storage = {
      units = [
        "paperless-consumer.service"
        "paperless-exporter.service"
        "paperless-scheduler.service"
        "paperless-task-queue.service"
        "paperless-web.service"
      ];
    };
    operations.units = [
      "paperless-consumer.service"
      "paperless-scheduler.service"
      "paperless-task-queue.service"
      "paperless-web.service"
      "paperless-exporter.service"
    ];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#paperless";
      acceptance = [
        "export-import-and-counts-match"
        "search-and-document-open-pass"
        "pending-consume-files-accounted-for"
      ];
      secretOwners = [
        "sops:paperless-admin-password"
        "regenerated:/srv/paperless/nixos-paperless-secret-key"
      ];
    };
    presentation = {
      group = "applications";
      title = "Paperless";
      icon = "paperless-ngx.png";
      description = "Document archive";
      order = 30;
    };
  };

  prowlarr = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 9696;
      monitorPath = "/ping";
    };
    state.paths = ["/var/lib/private/prowlarr"];
    operations.units = ["prowlarr.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#media-stack";
      acceptance = ["applications-and-authorized-indexer-definitions-load"];
      secretOwners = ["mutable-state:/var/lib/private/prowlarr"];
    };
    presentation = {
      group = "operations";
      title = "Prowlarr";
      icon = "prowlarr.png";
      description = "Media source coordination";
      order = 70;
    };
  };

  prometheus = {
    endpoint = {
      authorizationOwner = "host-local";
      exposure = "local";
      port = 9090;
      monitorPath = "/-/ready";
    };
    state.disposable = true;
    operations.units = ["prometheus.service"];
    recovery = {
      versionPolicy = "rebuild-from-archived-revision";
      runbook = "docs/homelab-recovery.md#grafana-and-prometheus";
      acceptance = ["targets-and-rules-load-with-empty-history"];
    };
  };

  qbittorrent = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 18080;
    };
    # The declarative container root holds qBittorrent resume/config state and
    # Mullvad's device login. The bind-mounted media tree is intentionally not
    # part of this recovery class.
    state.paths = ["/var/lib/nixos-containers/qbt"];
    backup.quiesce = [
      {
        # Stop socket activation first so health probes cannot restart the
        # container while Borg is archiving its mutable state.
        unit = "qbittorrent-proxy.socket";
        until = "archive";
      }
      {
        unit = "container@qbt.service";
        until = "archive";
      }
    ];
    storage.units = ["container@qbt.service"];
    operations.units = ["container@qbt.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#media-stack";
      acceptance = [
        "mullvad-reports-connected-before-daemon-start"
        "torrent-resume-state-and-categories-load"
      ];
      secretOwners = [
        "interactive:mullvad-account-login"
        "mutable-state:/var/lib/nixos-containers/qbt"
      ];
    };
    presentation = {
      group = "operations";
      title = "qBittorrent";
      icon = "qbittorrent.png";
      description = "Mullvad-isolated downloads";
      order = 80;
    };
  };

  radarr = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 7878;
      monitorPath = "/ping";
    };
    state.paths = ["/var/lib/radarr/.config/Radarr"];
    storage.units = ["radarr.service"];
    operations.units = ["radarr.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#media-stack";
      acceptance = ["movie-root-download-client-and-history-load"];
      secretOwners = ["mutable-state:/var/lib/radarr/.config/Radarr"];
    };
    presentation = {
      group = "operations";
      title = "Radarr";
      icon = "radarr.png";
      description = "Movie automation";
      order = 60;
    };
  };

  sabnzbd = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 18081;
      monitorPath = "/login/";
    };
    # Keep application state at its existing host path for a migration-free
    # bind mount; the container root separately preserves Mullvad's login.
    state.paths = [
      "/var/lib/nixos-containers/sab"
      "/var/lib/sabnzbd"
    ];
    backup.quiesce = [
      {
        # Stop socket activation first so monitoring and Servarr polling cannot
        # restart the container while Borg is archiving SABnzbd's state.
        unit = "sabnzbd-proxy.socket";
        until = "archive";
      }
      {
        unit = "container@sab.service";
        until = "archive";
      }
    ];
    storage.units = ["container@sab.service"];
    operations.units = ["container@sab.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#media-stack";
      acceptance = [
        "mullvad-reports-connected-before-daemon-start"
        "provider-uses-strict-tls"
        "queue-history-categories-and-download-clients-load"
      ];
      secretOwners = [
        "interactive:mullvad-account-login"
        "mutable-state:/var/lib/nixos-containers/sab"
        "mutable-state:/var/lib/sabnzbd"
      ];
    };
    presentation = {
      group = "operations";
      title = "SABnzbd";
      icon = "sabnzbd.png";
      description = "Mullvad-isolated Usenet downloads";
      order = 75;
    };
  };

  seerr = {
    endpoint = {
      authorizationOwner = "application";
      exposure = "public";
      hostname = "seerr.maximilian.pw";
      port = 5055;
      monitorPath = "/login";
    };
    # Kim retains stateVersion 24.05, so nixpkgs keeps Seerr's compatibility
    # StateDirectory name rather than migrating mutable state implicitly.
    state.paths = ["/var/lib/private/jellyseerr"];
    operations.units = ["seerr.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#media-stack";
      acceptance = ["jellyfin-sonarr-and-radarr-connections-load"];
      secretOwners = ["mutable-state:/var/lib/private/jellyseerr"];
    };
    presentation = {
      group = "applications";
      title = "Seerr";
      icon = "jellyseerr.png";
      description = "Media discovery and requests";
      order = 80;
    };
  };

  sonarr = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 8989;
      monitorPath = "/ping";
    };
    state.paths = ["/var/lib/sonarr/.config/NzbDrone"];
    storage.units = ["sonarr.service"];
    operations.units = ["sonarr.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#media-stack";
      acceptance = ["series-root-download-client-and-history-load"];
      secretOwners = ["mutable-state:/var/lib/sonarr/.config/NzbDrone"];
    };
    presentation = {
      group = "operations";
      title = "Sonarr";
      icon = "sonarr.png";
      description = "Television automation";
      order = 50;
    };
  };

  tunarr = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 8000;
      monitorPath = "/api/system/health";
    };
    state.paths = ["/var/lib/tunarr"];
    storage.units = ["tunarr.service"];
    operations.units = ["tunarr.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#media-stack";
      acceptance = [
        "jellyfin-source-channels-and-lineups-load"
        "hdhomerun-xmltv-and-representative-channel-play"
      ];
      secretOwners = ["mutable-state:/var/lib/tunarr"];
    };
    presentation = {
      group = "applications";
      title = "Tunarr";
      icon = "tunarr.png";
      description = "Custom live channels from the media library";
      order = 75;
    };
  };

  knot = {
    endpoint = {
      authorizationOwner = "application";
      exposure = "public";
      hostname = "knot.maximilian.pw";
      port = 5555;
      monitorPath = "/xrpc/_health";
    };
    state.paths = ["/srv/tangled/knot"];
    backup.quiesce = [
      {
        unit = "knot-rs.service";
        until = "archive";
      }
    ];
    storage.units = ["knot-rs.service"];
    operations.units = ["knot-rs.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#tangled";
      acceptance = ["knot-identity-repository-access-and-lfs-verified"];
      secretOwners = ["sops:knot-master-key" "mutable-state:/srv/tangled/knot"];
    };
  };

  atticd = {
    endpoint = {
      authorizationOwner = "application";
      exposure = "local";
      port = 8264;
      monitorPath = "/";
    };
    state.disposable = true;
    operations.units = ["atticd.service"];
    recovery = {
      versionPolicy = "rebuild-from-archived-revision";
      runbook = "docs/homelab-recovery.md#tangled";
      acceptance = ["spindle-can-populate-and-reuse-a-private-cache"];
      secretOwners = ["sops:atticd-environment" "sops:spindle-attic-key"];
    };
  };

  spindle = {
    endpoint = {
      authorizationOwner = "application";
      exposure = "public";
      hostname = "spindle.maximilian.pw";
      port = 6555;
      monitorPath = "/_health";
    };
    state.paths = ["/var/lib/spindle"];
    backup.quiesce = [
      {
        unit = "spindle.service";
        until = "archive";
      }
    ];
    operations.units = ["spindle.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#tangled";
      acceptance = ["owner-only-ci-and-nixos-microvm-job-verified"];
      secretOwners = ["sops:spindle-signing-key" "sops:spindle-oidc-key" "mutable-state:/var/lib/spindle"];
    };
  };

  roam = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 8799;
      # Enable Serve only after the control plane and Roam accept the name.
      provisionOnly = true;
    };
    operations.monitorException = "Pi Roam runs under the user's supervisor.";
  };

  t3code = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 51000;
      monitorPath = "/health";
    };
    state.paths = ["/home/maxpw/.local/share/t3code"];
    backup = {
      strategy = "archive-transform";
      artifacts = ["/var/backup/t3code/state.tar"];
      transformedPaths = ["/home/maxpw/.local/share/t3code"];
    };
    operations = {
      units = [];
      monitorException = "T3 Code is a user service; endpoint monitoring owns its availability.";
    };
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#t3-code";
      acceptance = [
        "sqlite-integrity-check-passes"
        "environment-and-attachments-load"
        "existing-worktree-opens"
        "authenticated-workspace-creation-succeeds"
      ];
      secretOwners = ["mutable-state:/home/maxpw/.local/share/t3code/userdata/secrets"];
    };
    presentation = {
      group = "operations";
      title = "T3 Code";
      icon = "mdi-code-braces";
      description = "Remote AI coding";
      order = 40;
    };
  };

  vaultwarden = {
    endpoint = {
      authorizationOwner = "tailscale";
      exposure = "tailnet";
      port = 19003;
      monitorPath = "/alive";
    };
    state = {
      paths = ["/var/lib/bitwarden_rs"];
      database = "vaultwarden";
    };
    operations.units = ["vaultwarden.service"];
    recovery = {
      versionPolicy = "restore-archived-version-first";
      runbook = "docs/homelab-recovery.md#vaultwarden";
      acceptance = [
        "representative-item-and-attachment-open"
        "send-and-rsa-identity-verified"
      ];
      secretOwners = [
        "sops:vaultwarden-environment"
        "mutable-state:/var/lib/bitwarden_rs"
      ];
    };
    presentation = {
      group = "applications";
      title = "Vaultwarden";
      icon = "vaultwarden.png";
      description = "Password manager";
      order = 50;
    };
  };
}
