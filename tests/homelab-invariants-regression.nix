{
  config,
  lib,
  pkgs,
}: let
  expect = import ./lib/expect.nix {inherit lib;};
  homelab = import ../homelab/inventory {inherit lib;};
  services = builtins.attrValues homelab.services;
  none = message: offenders:
    lib.assertMsg (offenders == []) "${message}: ${lib.concatMapStringsSep ", " toString offenders}";

  tunnel = config.services.cloudflared.tunnels.${homelab.infrastructure.cloudflare.tunnelId};
  publicHosts = lib.mapAttrsToList (_: endpoint: endpoint.host) homelab.publicEndpoints;
  misroutedPublicHosts = lib.mapAttrsToList (_: endpoint: endpoint.host) (lib.filterAttrs (_: endpoint: let
    ingress = tunnel.ingress.${endpoint.host} or null;
  in
    ingress
    == null
    || ingress.service != homelab.loopbackUrl endpoint.port
    || ingress.originRequest.httpHostHeader != endpoint.host)
  homelab.publicEndpoints);
  privateHosts = lib.concatLists (lib.mapAttrsToList (name: service:
    lib.optional (service.endpoint.hostname != null) service.endpoint.hostname
    ++ lib.optional (service.tailnetName != null) (homelab.privateHost name))
  (lib.filterAttrs (_: service: builtins.elem service.endpoint.exposure ["tailnet" "local"]) homelab.services));

  inherit (config.services.tangled) knot-rs spindle;
  inherit (config.services) atticd;
  atticEndpoint = homelab.services.atticd.endpoint;
  atticUrl = homelab.loopbackUrl atticEndpoint.port;
  inherit (spindle.pipelines) nixCache;
  firewall = config.networking.firewall;
  openTCPPorts = firewall.allowedTCPPorts ++ lib.concatMap (interface: interface.allowedTCPPorts) (builtins.attrValues firewall.interfaces);
  exposedLoopbackPorts = lib.concatMap (service:
    lib.optional (
      service.endpoint.bindScope
      == "loopback"
      && service.endpoint.port != null
      && builtins.elem service.endpoint.port openTCPPorts
    )
    "${service.name}:${toString service.endpoint.port}")
  services;

  unpinnedContainers = builtins.attrNames (lib.filterAttrs (_: container: !lib.hasInfix "@sha256:" container.image) config.virtualisation.oci-containers.containers);

  homepageCards = lib.concatMap (group: lib.concatMap (lib.mapAttrsToList lib.nameValuePair) (lib.concatLists (builtins.attrValues group))) config.services.homepage-dashboard.services;
  unmonitoredCards = map (card: card.name) (builtins.filter (card: !lib.hasPrefix "http://127.0.0.1:" (card.value.siteMonitor or "")) homepageCards);

  authTemplates = map (name: config.sops.templates.${name}) ["cliproxyapi-public-auth.conf" "cliproxyapi-upstream-auth.conf"];

  srvUnitsWithoutMount = builtins.filter (unit: let
    service = config.systemd.services.${unit};
  in
    !(builtins.elem "srv.mount" service.requires && builtins.elem "srv.mount" service.after))
  homelab.srvConsumers;

  downloaderInvariants = name: user: let
    container = config.containers.${name};
    guest = container.config;
    hostUnit = config.systemd.services."container@${name}";
  in
    expect.all "${name} must stay inside Mullvad with stable media identities and wait for the secondary media disk" [
      container.privateNetwork
      container.enableTun
      guest.services.mullvad-vpn.enable
      guest.services.mullvad-vpn.enableEarlyBootBlocking
      (guest.users.groups.media.gid == config.users.groups.media.gid)
      (guest.users.users.${user}.uid == config.users.users.${user}.uid)
      (builtins.elem "media-secondary-directories.service" hostUnit.requires)
      (builtins.elem "media-secondary-directories.service" hostUnit.after)
    ];

  mediaRoots = ["/srv/media" "/srv/media-secondary"];
  backedUpMedia = builtins.filter (path:
    lib.any (root: path == root || lib.hasPrefix "${root}/" path || lib.hasPrefix "${path}/" root) mediaRoots)
  config.services.borgbackup.jobs.main.paths;
in
  assert lib.assertMsg (lib.sort lib.lessThan (builtins.attrNames tunnel.ingress) == lib.sort lib.lessThan publicHosts)
  "Cloudflare ingress hosts must match the public service inventory exactly";
  assert none "public hosts must route to their own loopback origin with their exact Host header" misroutedPublicHosts;
  assert lib.assertMsg (tunnel.default == "http_status:404")
  "undeclared Cloudflare hostnames must reach the 404 fallback";
  assert none "tailnet and local hosts must never be reachable through Cloudflare" (builtins.filter (host: tunnel.ingress ? ${host}) privateHosts);
  assert none "loopback-bound services must not have firewall openings" exposedLoopbackPorts;
  assert expect.all "Tangled must start closed to new members and only serve through the tunnel" [
    knot-rs.enable
    spindle.enable
    (knot-rs.settings.server.admins == [spindle.server.owner])
    (knot-rs.settings.acl.admission == "closed")
    (spindle.server.admission == "closed" && spindle.server.admins == [] && spindle.allowList == [])
    (knot-rs.settings.server.hostname == homelab.publicEndpoints.knot.host)
    (spindle.server.hostname == homelab.publicEndpoints.spindle.host)
    (knot-rs.settings.server.listen_addr == "127.0.0.1:${toString homelab.publicEndpoints.knot.port}")
    (spindle.server.listenAddr == "127.0.0.1:${toString homelab.publicEndpoints.spindle.port}")
    (!knot-rs.openFirewall && lib.hasPrefix "127.0.0.1:" knot-rs.settings.server.ssh_listen_addr)
  ];
  assert expect.all "Spindle must sign workflow identities at its public origin with a dedicated runtime key" [
    (spindle.oidc.issuer == homelab.publicEndpoints.spindle.url)
    (spindle.oidc.keyPath == config.sops.secrets.spindle-oidc-key.path)
    (spindle.oidc.keyPath != spindle.keyPath && spindle.oidc.keyPath != nixCache.attic.keyPath)
    (lib.hasPrefix "/run/secrets/" spindle.oidc.keyPath)
  ];
  assert expect.all "Attic must stay local to Spindle with repository-scoped writes and no host trust" [
    atticd.enable
    (atticEndpoint.exposure == "local")
    ("http://${atticd.settings.listen}" == atticUrl)
    (atticd.settings.allowed-hosts == [atticd.settings.listen])
    (atticd.environmentFile == config.sops.secrets.atticd-environment.path)
    (nixCache.attic.keyPath == config.sops.secrets.spindle-attic-key.path)
    (nixCache.attic.url == atticUrl)
    (nixCache.attic.maxMiB == 100 * 1024)
    (nixCache.uploadUrl == "" && !nixCache.sharePrivateBuilds)
    (builtins.elem "https://cache.nixos.org" nixCache.readUrls)
    (lib.all (url: !lib.hasPrefix atticUrl url) config.nix.settings.substituters)
  ];
  assert expect.all "Spindle must fit two concurrent guests including both runner buffers" [
    (spindle.server.maxJobCount == 2)
    (spindle.pipelines.workflowTimeout == "90m")
    (spindle.pipelines.microvm.limits.workflow
      == {
        vcpus = 4;
        memoryMiB = 8192 + 96;
        diskMiB = 32768;
      })
    (spindle.pipelines.microvm.limits.total
      == {
        vcpus = 8;
        memoryMiB = 2 * (8192 + 96);
        diskMiB = 65536;
      })
  ];
  assert none "OCI containers must pin an immutable image digest" unpinnedContainers;
  assert none "homepage cards must monitor their loopback origin" unmonitoredCards;
  assert lib.assertMsg (lib.all (template: template.owner == config.services.nginx.user && template.mode == "0400") authTemplates)
  "CLIProxyAPI auth maps must be readable only by nginx";
  assert none "units that use /srv must require and order after srv.mount" srvUnitsWithoutMount;
  assert downloaderInvariants "qbt" "qbittorrent";
  assert downloaderInvariants "sab" "sabnzbd";
  assert expect.all "downloaders must run only inside their Mullvad containers" [
    (!config.services.mullvad-vpn.enable)
    (!config.services.qbittorrent.enable)
    (!config.services.sabnzbd.enable)
  ];
  assert none "Borg must not archive replaceable downloaded media" backedUpMedia;
    pkgs.runCommand "homelab-invariants-regression" {
      nativeBuildInputs = [pkgs.bash pkgs.coreutils pkgs.gnused pkgs.jq pkgs.python3];
    } ''
      python3 ${../homelab/media/media-manager-api-env-test.py} ${../homelab/media/media-manager-api-env.py}

      # Run the deployed Tunarr ExecStartPre against disposable state; the
      # upstream CLI it replaced never exits, which hangs boot.
      sed "s|export TUNARR_SETTINGS_FILE=.*|export TUNARR_SETTINGS_FILE=$PWD/settings.json|" \
        ${config.systemd.services.tunarr.serviceConfig.ExecStartPre} > reconcile-settings
      timeout 5 bash reconcile-settings
      jq -e \
        --arg ffmpeg ${lib.getExe pkgs.ffmpeg} \
        --arg ffprobe ${lib.getExe' pkgs.ffmpeg "ffprobe"} \
        '.settings.ffmpeg.ffmpegExecutablePath == $ffmpeg and .settings.ffmpeg.ffprobeExecutablePath == $ffprobe' \
        settings.json > /dev/null

      touch "$out"
    ''
