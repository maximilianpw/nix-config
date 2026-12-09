{
  config,
  homelab,
  lib,
  pkgs,
  ...
}: let
  monitoringCfg = config.homelab.monitoring;
  inherit (homelab) endpoints;
  prometheus = config.services.prometheus;
  inherit (prometheus) alertmanager exporters;
  cliProxy = import ../../modules/cliproxyapi/config.nix;
  cliProxyCredentialName = "cliproxyapi-local-api-key";
  cliProxyReadinessFile = "${nodeExporterTextfileDirectory}/cliproxyapi-readiness.prom";
  alertReceiverName =
    if monitoringCfg.alertWebhookUrlFile == null
    then "local-sink"
    else "configured-webhook";
  alertWebhookCredentialName = "homelab-alert-webhook-url";
  alertWebhookCredentialPath = "/run/credentials/alertmanager.service/${alertWebhookCredentialName}";
  importantSystemdUnits =
    homelab.importantSystemdUnits
    ++ lib.optionals (monitoringCfg.hostHeartbeatUrlFile != null) [
      "homelab-host-heartbeat.service"
      "homelab-host-heartbeat.timer"
    ];
  # Attribute builds and interactive work without treating aggregate slices or
  # the Nix daemon as application-health targets.
  resourceSystemdUnits = importantSystemdUnits ++ ["nix-daemon.service" "user.slice"];

  escapeRegex = lib.replaceStrings ["."] ["[.]"];
  systemdUnitExpression = "^(${lib.concatMapStringsSep "|" escapeRegex importantSystemdUnits})$";
  grafanaHomeDashboard = pkgs.writeText "kim-overview.json" (builtins.readFile ./grafana/kim-overview.json);
  tempoEndpoint = homelab.services.tempo.endpoint;
  # The module's StateDirectory; DynamicUser keeps it in /var/lib/private.
  tempoStateDirectory = "/var/lib/tempo";
  nodeExporterTextfileDirectory = "/var/lib/prometheus-node-exporter-text-files";
  systemdResourceMetrics = pkgs.writeShellApplication {
    name = "homelab-systemd-metrics";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.gawk
      pkgs.systemd
    ];
    text = ''
      export SYSTEMCTL_BIN=${lib.getExe' pkgs.systemd "systemctl"}
      export AWK_BIN=${lib.getExe pkgs.gawk}
      export HOMELAB_METRICS_DIR=${lib.escapeShellArg nodeExporterTextfileDirectory}
      exec ${lib.getExe pkgs.bash} ${./homelab-systemd-metrics.sh} ${lib.escapeShellArgs resourceSystemdUnits}
    '';
  };
  storageKernelMetrics = pkgs.writeShellApplication {
    name = "homelab-storage-kernel-metrics";
    text = ''
      export JOURNALCTL_BIN=${lib.getExe' pkgs.systemd "journalctl"}
      export HOMELAB_METRICS_DIR=${lib.escapeShellArg nodeExporterTextfileDirectory}
      exec ${lib.getExe pkgs.python3} ${./homelab-storage-kernel-metrics.py}
    '';
  };
  mediaSmartCheck = pkgs.writeShellApplication {
    name = "homelab-media-smart-check";
    text = ''
      export SMARTCTL_BIN=${lib.getExe' pkgs.smartmontools "smartctl"}
      export JQ_BIN=${lib.getExe pkgs.jq}
      export HOMELAB_MEDIA_SMART_DEVICE=/dev/disk/by-id/ata-ST5000LM000-2AN170_WCJ23AWJ
      exec ${lib.getExe pkgs.bash} ${./homelab-media-smart-check.sh}
    '';
  };
  publicIngressCheck = pkgs.writeShellApplication {
    name = "homelab-public-ingress-check";
    text = ''
      export CURL_BIN=${lib.getExe pkgs.curl}
      export HOMELAB_PUBLIC_URLS=${lib.escapeShellArg (lib.concatMapStringsSep " " (endpoint: endpoint.publicMonitorUrl) (builtins.attrValues homelab.publicEndpoints))}
      exec ${lib.getExe pkgs.bash} ${./homelab-public-ingress-check.sh} "$@"
    '';
  };
  # The public /healthz is answered by nginx alone, so this authenticated
  # loopback probe is the only signal that CLIProxyAPI itself is serving.
  # /v1/models is served from the in-process model registry: it exercises the
  # SOPS-rendered API key without sending a billable provider request. The
  # destination is fixed here; the blackbox exporter was rejected because its
  # unauthenticated /probe endpoint lets any loopback caller pick the target
  # that receives the bearer token.
  cliProxyReadinessProbe = pkgs.writeShellApplication {
    name = "cliproxyapi-readiness-probe";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.curl
    ];
    text = ''
      export CURL_BIN=${lib.getExe pkgs.curl}
      export CLIPROXYAPI_MODELS_URL=${lib.escapeShellArg "${cliProxy.baseUrl}/v1/models"}
      export HOMELAB_METRICS_DIR=${lib.escapeShellArg nodeExporterTextfileDirectory}
      exec ${lib.getExe pkgs.bash} ${./cliproxyapi-readiness-probe.sh}
    '';
  };
  hostHeartbeat = pkgs.writeShellApplication {
    name = "homelab-host-heartbeat";
    runtimeInputs = [pkgs.curl];
    text = ''
      export CURL_BIN=${lib.getExe pkgs.curl}
      export HOMELAB_HEALTHCHECK_URL_FILE=${lib.escapeShellArg monitoringCfg.hostHeartbeatUrlFile}
      exec ${lib.getExe pkgs.bash} ${./healthcheck-ping.sh} success
    '';
  };
  grafanaSecretKeySetup = pkgs.writeShellScript "grafana-secret-key-setup" ''
    set -eu

    key_file=/var/lib/grafana/secret_key
    if [ ! -s "$key_file" ]; then
      umask 077
      temporary_key="$(${lib.getExe' pkgs.coreutils "mktemp"} /var/lib/grafana/secret_key.XXXXXX)"
      ${lib.getExe pkgs.openssl} rand -hex 32 > "$temporary_key"
      ${lib.getExe' pkgs.coreutils "mv"} "$temporary_key" "$key_file"
    fi
  '';
  scrape = jobName: port: {
    job_name = jobName;
    static_configs = [
      {targets = ["127.0.0.1:${toString port}"];}
    ];
  };
  alert = name: expression: duration: severity: summary: {
    alert = name;
    expr = expression;
    "for" = duration;
    labels = {inherit severity;};
    annotations = {inherit summary;};
  };
  blackboxHttp2xx = {
    prober = "http";
    timeout = "10s";
    http = {
      preferred_ip_protocol = "ip4";
      follow_redirects = true;
      headers.User-Agent = "maximilian-homelab-monitor/1";
      # Tunarr's health endpoint returns HTTP 200 even when a component is
      # unhealthy. Treat its compact JSON error marker as a failed probe.
      fail_if_body_matches_regexp = [
        ''"type":"error"''
        ''"installed":false''
        ''"maintenance":true''
        ''"needsDbUpgrade":true''
      ];
    };
  };
  blackboxConfig = (pkgs.formats.yaml {}).generate "homelab-blackbox.yaml" {
    modules = {
      http_2xx = blackboxHttp2xx;
      # Public probes hairpin through Kim's ISP to Cloudflare and back down the
      # tunnel. That path regularly stalls healthy requests for 10-12s, so a
      # loopback-sized timeout reports reachable endpoints as down.
      public_http_2xx = blackboxHttp2xx // {timeout = "25s";};
    };
  };
  publicIngressScrape = {
    job_name = "public-ingress";
    scrape_interval = "5m";
    # Blackbox caps its probe at the scrape timeout Prometheus advertises.
    scrape_timeout = "30s";
    metrics_path = "/probe";
    params.module = ["public_http_2xx"];
    static_configs = [
      {targets = map (endpoint: endpoint.publicMonitorUrl) (builtins.attrValues homelab.publicEndpoints);}
    ];
    relabel_configs = [
      {
        source_labels = ["__address__"];
        target_label = "__param_target";
      }
      {
        source_labels = ["__param_target"];
        target_label = "instance";
      }
      {
        target_label = "__address__";
        replacement = "127.0.0.1:${toString exporters.blackbox.port}";
      }
    ];
  };
  localBackendScrape = {
    job_name = "local-backends";
    scrape_interval = "1m";
    metrics_path = "/probe";
    params.module = ["http_2xx"];
    static_configs = [
      {targets = map (endpoint: endpoint.monitorUrl) (builtins.attrValues homelab.monitoredOrigins);}
    ];
    inherit (publicIngressScrape) relabel_configs;
  };
  homelabRuleGroups = [
    {
      name = "homelab-adaptive-baselines";
      interval = "1m";
      rules = [
        {
          record = "homelab:node_cpu_busy:ratio5m";
          expr = ''1 - avg(rate(node_cpu_seconds_total{mode="idle"}[5m])) - avg(rate(node_cpu_seconds_total{mode="iowait"}[5m]))'';
        }
        {
          record = "homelab:node_cpu_busy:mean24h";
          expr = ''avg_over_time(homelab:node_cpu_busy:ratio5m[24h])'';
        }
        {
          record = "homelab:node_cpu_busy:stddev24h";
          expr = ''stddev_over_time(homelab:node_cpu_busy:ratio5m[24h])'';
        }
        {
          record = "homelab:node_cpu_busy:upper24h";
          expr = ''homelab:node_cpu_busy:mean24h + 3 * homelab:node_cpu_busy:stddev24h'';
        }
      ];
    }
    {
      name = "homelab-operations";
      rules = [
        (alert "HomelabNodeExporterDown" ''absent(up{job="node"}) or up{job="node"} == 0'' "5m" "critical" "The node exporter is absent or unreachable")
        (alert "HomelabSystemdExporterDown" ''absent(up{job="systemd"}) or up{job="systemd"} == 0'' "5m" "critical" "The systemd exporter is absent or unreachable")
        (alert "HomelabAlertmanagerDown" ''absent(up{job="alertmanager"}) or up{job="alertmanager"} == 0'' "5m" "critical" "Alertmanager is absent or unreachable")
        (alert "HomelabSmartctlExporterDown" ''absent(up{job="smartctl"}) or up{job="smartctl"} == 0'' "5m" "critical" "The SMART exporter is absent or unreachable")
        (alert "HomelabLocalBackendDown" ''absent(probe_success{job="local-backends"}) or probe_success{job="local-backends"} == 0 or up{job="local-backends"} == 0'' "10m" "critical" "A declared homelab backend is unhealthy")
        (alert "HomelabPublicIngressDown" ''absent(probe_success{job="public-ingress"}) or probe_success{job="public-ingress"} == 0 or up{job="public-ingress"} == 0'' "10m" "critical" "A declared public ingress endpoint is unreachable")
        (alert "CLIProxyAPIBackendUnready" ''cliproxyapi_backend_ready == 0'' "5m" "critical" "CLIProxyAPI on loopback is not answering authenticated model listings")
        # Fires about six minutes after the last write: three missed one-minute
        # runs cross the 180s threshold, then the condition must hold for 3m.
        (alert "CLIProxyAPIReadinessProbeStale" ''absent(node_textfile_mtime_seconds{file="${cliProxyReadinessFile}"}) or time() - node_textfile_mtime_seconds{file="${cliProxyReadinessFile}"} > 180'' "3m" "warning" "The CLIProxyAPI readiness probe has not refreshed for more than three minutes")
        (alert "HomelabBackupStale" ''absent(homelab_backup_last_success_timestamp_seconds) or (time() - homelab_backup_last_success_timestamp_seconds > 129600)'' "15m" "critical" "No successful local backup has been recorded in 36 hours")
        (alert "HomelabBorgCheckStale" ''absent(homelab_borg_check_last_success_timestamp_seconds) or (time() - homelab_borg_check_last_success_timestamp_seconds > 777600)'' "30m" "critical" "No successful Borg consistency check has been recorded in 9 days")
        (alert "HomelabBorgVerifyStale" ''absent(homelab_borg_verify_last_success_timestamp_seconds) or (time() - homelab_borg_verify_last_success_timestamp_seconds > 3456000)'' "1h" "warning" "No successful cryptographic Borg verification has been recorded in 40 days")
        (alert "HomelabSrvAbsent" ''absent(node_filesystem_size_bytes{mountpoint="/srv",fstype!="rootfs"})'' "5m" "critical" "/srv is absent from node-exporter filesystem metrics")
        (alert "HomelabMediaSecondaryAbsent" ''absent(node_filesystem_size_bytes{mountpoint="/srv/media-secondary",fstype!="rootfs"})'' "15m" "warning" "The LaCie media disk is not mounted, so downloaders are stopped")
        (alert "HomelabFilesystemWarning" ''100 * (1 - node_filesystem_avail_bytes{mountpoint=~"/|/srv|/srv/media-secondary"} / node_filesystem_size_bytes{mountpoint=~"/|/srv|/srv/media-secondary"}) > 80'' "30m" "warning" "A primary filesystem is more than 80% full")
        # Forecast the critical threshold, not literal disk exhaustion. The
        # free-space gate and one-hour hold avoid low-use/short-burst noise.
        (alert "HomelabFilesystemFillingSoon" ''node_filesystem_avail_bytes{mountpoint=~"/|/srv|/srv/media-secondary",fstype!="rootfs"} / node_filesystem_size_bytes < 0.3 and predict_linear(node_filesystem_avail_bytes{mountpoint=~"/|/srv|/srv/media-secondary",fstype!="rootfs"}[24h], 7 * 86400) < 0.1 * node_filesystem_size_bytes'' "1h" "warning" "A filesystem is projected to cross 90% utilization within seven days")
        (alert "HomelabFilesystemCritical" ''100 * (1 - node_filesystem_avail_bytes{mountpoint=~"/|/srv|/srv/media-secondary"} / node_filesystem_size_bytes{mountpoint=~"/|/srv|/srv/media-secondary"}) > 90'' "15m" "critical" "A primary filesystem is more than 90% full")
        (alert "HomelabFilesystemReadOnly" ''node_filesystem_readonly{mountpoint=~"/|/srv|/srv/media-secondary",fstype!="rootfs"} == 1'' "1m" "critical" "An operational filesystem has become read-only")
        (alert "HomelabFilesystemDeviceError" ''node_filesystem_device_error{mountpoint=~"/|/srv|/srv/media-secondary",fstype!="rootfs"} == 1'' "1m" "critical" "The node exporter cannot read an operational filesystem")
        (alert "HomelabSmartFailure" ''smartctl_device_smart_status != 1'' "5m" "critical" "SMART reports an unhealthy storage device")
        (alert "HomelabNvmeTemperatureHigh" ''smartctl_device_temperature{temperature_type="current"} > 80'' "15m" "warning" "An NVMe device has remained above 80°C")
        (alert "HomelabPostgresExporterDown" ''absent(pg_up) or pg_up == 0'' "5m" "critical" "The PostgreSQL exporter cannot query PostgreSQL")
        (alert "HomelabImportantUnitFailed" ''systemd_unit_state{state="failed"} == 1'' "10m" "critical" "An important homelab systemd unit is failed")
        (alert "HomelabRepeatedServiceRestarts" ''increase(systemd_service_restart_total[30m]) > 3'' "10m" "warning" "An important homelab service is repeatedly restarting")
        (alert "HomelabCpuAnomaly" ''count_over_time(homelab:node_cpu_busy:ratio5m[24h]) >= 1380 and homelab:node_cpu_busy:ratio5m > clamp_min(homelab:node_cpu_busy:upper24h, 0.4)'' "15m" "warning" "CPU use is above both 40% and Kim's adaptive 24-hour baseline")
        (alert "HomelabStaleDockerContainers" ''homelab_docker_stale_containers > 0'' "1h" "warning" "One or more running Docker containers are older than three days without a keep label")
        (alert "HomelabDockerContainerUnhealthy" ''homelab_docker_unhealthy_containers > 0'' "10m" "warning" "One or more Docker containers report an unhealthy state")
        (alert "HomelabContainerAuditStale" ''absent(node_textfile_mtime_seconds{file="${nodeExporterTextfileDirectory}/homelab-docker-containers.prom"}) or time() - node_textfile_mtime_seconds{file="${nodeExporterTextfileDirectory}/homelab-docker-containers.prom"} > 900'' "10m" "warning" "The Docker container audit has not refreshed for more than 15 minutes")
        (alert "HomelabStorageKernelErrors" ''sum(homelab_storage_kernel_errors) > 0'' "1m" "warning" "Retained kernel logs contain storage I/O, filesystem errors or journal aborts in the last 15 minutes")
        (alert "HomelabStorageKernelMetricsStale" ''absent(node_textfile_mtime_seconds{file="${nodeExporterTextfileDirectory}/homelab-storage-kernel.prom"}) or time() - node_textfile_mtime_seconds{file="${nodeExporterTextfileDirectory}/homelab-storage-kernel.prom"} > 180'' "3m" "warning" "Storage kernel error metrics have not refreshed for more than three minutes")
        (alert "HomelabSystemdMetricsStale" ''absent(node_textfile_mtime_seconds{file="${nodeExporterTextfileDirectory}/homelab-systemd-resources.prom"}) or time() - node_textfile_mtime_seconds{file="${nodeExporterTextfileDirectory}/homelab-systemd-resources.prom"} > 180'' "3m" "warning" "Systemd resource metrics have not refreshed for more than three minutes")
      ];
    }
  ];
  homelabRules = (pkgs.formats.yaml {}).generate "homelab-prometheus-rules.yaml" {groups = homelabRuleGroups;};
  monitoredEndpoints = lib.filter (
    service: service.endpoint.exposure != "none" && service.endpoint.port != null
  ) (builtins.attrValues homelab.services);
  portsForBindScope = bindScope:
    map (service: service.endpoint.port) (
      lib.filter (service: service.endpoint.bindScope == bindScope) monitoredEndpoints
    );
  loopbackPorts = portsForBindScope "loopback";
  hostPorts = portsForBindScope "host";
  tailscaleServiceNames = map (service: service.tailscaleServiceName) (
    lib.filter (service: service.tailscaleServiceName != null) (builtins.attrValues homelab.services)
  );
  homelabCheck = pkgs.writeShellApplication {
    name = "homelab-check";
    runtimeInputs = [
      pkgs.coreutils
      pkgs.curl
      pkgs.gawk
      pkgs.iproute2
      pkgs.jq
      pkgs.systemd
      config.services.tailscale.package
      pkgs.util-linux
    ];
    text = ''
      export FINDMNT_BIN=${lib.getExe' pkgs.util-linux "findmnt"}
      export SYSTEMCTL_BIN=${lib.getExe' pkgs.systemd "systemctl"}
      export SS_BIN=${lib.getExe' pkgs.iproute2 "ss"}
      export TAILSCALE_BIN=${lib.getExe config.services.tailscale.package}
      export JQ_BIN=${lib.getExe pkgs.jq}
      export CURL_BIN=${lib.getExe pkgs.curl}
      export ID_BIN=${lib.getExe' pkgs.coreutils "id"}
      export HOMELAB_REQUIRED_MOUNTS=${lib.escapeShellArg "/ /srv /mnt/backups"}
      export HOMELAB_OPTIONAL_AUTOMOUNTS=${lib.escapeShellArg "/mnt/backups"}
      export HOMELAB_IMPORTANT_UNITS=${lib.escapeShellArg (lib.concatStringsSep " " importantSystemdUnits)}
      export HOMELAB_LOOPBACK_PORTS=${lib.escapeShellArg (lib.concatMapStringsSep " " toString loopbackPorts)}
      export HOMELAB_HOST_PORTS=${lib.escapeShellArg (lib.concatMapStringsSep " " toString hostPorts)}
      export HOMELAB_TAILSCALE_SERVICES=${lib.escapeShellArg (lib.concatStringsSep " " tailscaleServiceNames)}
      export HOMELAB_CLOUDFLARED_UNIT=${lib.escapeShellArg homelab.infrastructure.cloudflare.unit}
      export HOMELAB_PROMETHEUS_URL=${lib.escapeShellArg (homelab.loopbackUrl prometheus.port)}
      export HOMELAB_INSPECT_BIN=homelab-backup-inspect
      exec ${lib.getExe pkgs.bash} ${./homelab-check.sh} "$@"
    '';
  };
in {
  options.homelab.monitoring = {
    ruleGroups = lib.mkOption {
      type = lib.types.listOf lib.types.attrs;
      readOnly = true;
      internal = true;
      default = homelabRuleGroups;
      description = "Prometheus rule groups rendered into the homelab rule file, exposed for regression tests.";
    };
    alertWebhookUrlFile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/run/secrets/homelab-alert-webhook-url";
      description = "Root-readable runtime file containing an Alertmanager webhook receiver URL. Systemd exposes it to Alertmanager as a private service credential; alerts remain visible in the local sink when unset.";
    };
    hostHeartbeatUrlFile = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = null;
      example = "/run/secrets/homelab-host-healthcheck-url";
      description = "Runtime file containing an external dead-man ping URL for Kim's five-minute heartbeat.";
    };
  };

  config = {
    custom.backup.applicationVersions = {
      grafana = config.services.grafana.package.version;
      prometheus = config.services.prometheus.package.version;
      tempo = pkgs.tempo.version;
    };

    environment.systemPackages = [homelabCheck publicIngressCheck mediaSmartCheck];

    # The credential is loaded per run, so a rotated key is used by the next
    # timer tick. sops-nix issues try-restart, which does not start an idle
    # oneshot; an immediate re-probe needs an explicit systemctl start.
    sops.secrets.${cliProxyCredentialName}.restartUnits = ["cliproxyapi-readiness-probe.service"];

    services = {
      prometheus = {
        enable = true;
        listenAddress = "127.0.0.1";
        port = homelab.services.prometheus.endpoint.port;
        checkConfig = true;
        retentionTime = "30d";
        extraFlags = ["--storage.tsdb.retention.size=5GB"];
        globalConfig = {
          scrape_interval = "20s";
          evaluation_interval = "20s";
        };
        ruleFiles = [homelabRules];
        alertmanagers = [
          {
            static_configs = [
              {targets = ["127.0.0.1:${toString alertmanager.port}"];}
            ];
          }
        ];
        scrapeConfigs = [
          (scrape "node" exporters.node.port)
          (scrape "systemd" exporters.systemd.port)
          (scrape "smartctl" exporters.smartctl.port)
          (scrape "postgres" exporters.postgres.port)
          (scrape "prometheus" prometheus.port)
          (scrape "alertmanager" alertmanager.port)
          {
            job_name = "cloudflared";
            static_configs = [{targets = [config.systemd.services."cloudflared-tunnel-${homelab.infrastructure.cloudflare.tunnelId}".environment.TUNNEL_METRICS];}];
          }
          localBackendScrape
          publicIngressScrape
          {
            job_name = "cliproxy-quota";
            scrape_interval = "5m";
            scrape_timeout = "30s";
            static_configs = [{targets = ["${cliProxy.host}:${toString cliProxy.quotaPort}"];}];
          }
        ];

        alertmanager = {
          enable = true;
          listenAddress = "127.0.0.1";
          openFirewall = false;
          checkConfig = true;
          configuration = {
            route = {
              receiver = alertReceiverName;
              group_by = ["alertname"];
              group_wait = "30s";
              group_interval = "5m";
              repeat_interval = "4h";
            };
            receivers = [
              ({name = alertReceiverName;}
                // lib.optionalAttrs (monitoringCfg.alertWebhookUrlFile != null) {
                  webhook_configs = [
                    {
                      url_file = alertWebhookCredentialPath;
                      send_resolved = true;
                    }
                  ];
                })
            ];
          };
        };

        exporters = {
          blackbox = {
            enable = true;
            listenAddress = "127.0.0.1";
            openFirewall = false;
            configFile = blackboxConfig;
          };
          node = {
            enable = true;
            listenAddress = "127.0.0.1";
            openFirewall = false;
            # Keep filesystem series focused on the operational filesystems;
            # CPU, memory, diskstats, netdev, uptime, and hwmon are default collectors.
            enabledCollectors = ["textfile"];
            extraFlags = [
              "--collector.filesystem.mount-points-include=^/(|srv|srv/media-secondary)$"
              "--collector.textfile.directory=${nodeExporterTextfileDirectory}"
            ];
          };
          systemd = {
            enable = true;
            listenAddress = "127.0.0.1";
            openFirewall = false;
            extraFlags = [
              "--systemd.collector.unit-include=${systemdUnitExpression}"
              "--systemd.collector.enable-restart-count"
            ];
          };
          smartctl = {
            enable = true;
            listenAddress = "127.0.0.1";
            openFirewall = false;
            # These are the currently monitored NVMe namespaces, not stable disk
            # identities. Reconcile them with model/serial data using "Storage
            # identities" in docs/homelab-recovery.md after hardware changes.
            devices = [
              "/dev/nvme0n1"
              "/dev/nvme1n1"
            ];
          };
          postgres = {
            enable = true;
            listenAddress = "127.0.0.1";
            openFirewall = false;
            # A matching OS and database role lets peer authentication work without
            # a stored credential or PostgreSQL superuser access.
            dataSourceName = "user=postgres-exporter database=postgres host=/run/postgresql sslmode=disable";
            extraFlags = lib.optionals (lib.versionAtLeast config.services.postgresql.package.version "17") [
              "--collector.stat_checkpointer"
            ];
          };
        };
      };

      postgresql.ensureUsers = [{name = "postgres-exporter";}];

      # Determinate Nix traces, queried by the Determinate Nix dashboard. Its
      # TraceQL metrics queries need Tempo 2.x's local-blocks processor; Nix
      # spans are internal rather than server spans, so keep every span.
      tempo = {
        enable = true;
        settings = {
          stream_over_http_enabled = true;
          server = {
            http_listen_address = "127.0.0.1";
            http_listen_port = tempoEndpoint.monitorPort;
            grpc_listen_address = "127.0.0.1";
            grpc_listen_port = 9095;
            log_level = "warn";
          };
          memberlist.bind_addr = ["127.0.0.1"];
          usage_report.reporting_enabled = false;
          distributor.receivers.otlp.protocols.http.endpoint = "127.0.0.1:${toString tempoEndpoint.port}";
          compactor.compaction.block_retention = "720h";
          # The dashboard opens on 24h; Tempo's default 3h cap fails every
          # metrics panel. Allow queries across the whole retention window.
          query_frontend.metrics.max_duration = "720h";
          metrics_generator = {
            storage.path = "${tempoStateDirectory}/generator/wal";
            traces_storage.path = "${tempoStateDirectory}/generator/traces";
            processor.local_blocks = {
              filter_server_spans = false;
              flush_to_storage = true;
            };
          };
          overrides.defaults.metrics_generator.processors = ["local-blocks"];
          storage.trace = {
            backend = "local";
            wal.path = "${tempoStateDirectory}/wal";
            local.path = "${tempoStateDirectory}/blocks";
          };
        };
      };

      grafana = {
        enable = true;
        openFirewall = false;
        settings = {
          server = {
            http_addr = "127.0.0.1";
            http_port = endpoints.grafana.port;
            domain = endpoints.grafana.host;
            root_url = "${endpoints.grafana.url}/";
            # The service is loopback-only, and Homepage probes /api/health through
            # 127.0.0.1. Tailscale Serve remains the only browser-facing ingress.
            enforce_domain = false;
          };
          security = {
            disable_initial_admin_creation = true;
            cookie_secure = true;
            strict_transport_security = true;
            # Grafana 13 requires an explicit encryption key. Generate it once as
            # private disposable state; this deployment provisions no DB secrets.
            secret_key = "$__file{/var/lib/grafana/secret_key}";
          };
          users = {
            allow_sign_up = false;
            allow_org_create = false;
            auto_assign_org = true;
            auto_assign_org_role = "Editor";
          };
          auth.disable_login_form = true;
          "auth.basic".enabled = false;
          "auth.anonymous".enabled = false;
          "auth.proxy" = {
            enabled = true;
            header_name = "Tailscale-User-Login";
            header_property = "email";
            auto_sign_up = true;
            # Tailscale Services strips spoofed identity headers, injects its own,
            # and preserves the client's Tailnet source address. Grafana expects a
            # comma-separated string here; a Nix list is rendered space-separated.
            whitelist = "127.0.0.1, ::1, 100.64.0.0/10, fd7a:115c:a1e0::/48";
          };
          analytics = {
            reporting_enabled = false;
            check_for_updates = false;
            check_for_plugin_updates = false;
            feedback_links_enabled = false;
          };
          dashboards.default_home_dashboard_path = "${grafanaHomeDashboard}";
        };
        provision = {
          enable = true;
          datasources.settings = {
            apiVersion = 1;
            prune = true;
            datasources = [
              {
                name = "Prometheus";
                uid = "prometheus";
                type = "prometheus";
                access = "proxy";
                url = homelab.loopbackUrl prometheus.port;
                isDefault = true;
                editable = false;
                jsonData = {
                  timeInterval = "20s";
                  manageAlerts = false;
                };
              }
              {
                name = "Tempo";
                uid = "tempo";
                type = "tempo";
                access = "proxy";
                url = homelab.loopbackUrl tempoEndpoint.monitorPort;
                editable = false;
              }
            ];
          };
          dashboards.settings = {
            apiVersion = 1;
            providers = [
              {
                name = "homelab";
                type = "file";
                disableDeletion = true;
                editable = false;
                updateIntervalSeconds = 30;
                options = {
                  path = ./grafana;
                  foldersFromFilesStructure = false;
                };
              }
            ];
          };
        };
      };
    };

    systemd = {
      tmpfiles.settings."10-homelab-metrics"."${nodeExporterTextfileDirectory}".d = {
        user = "root";
        group = "root";
        mode = "0755";
      };

      timers = {
        homelab-storage-kernel-metrics = {
          description = "Refresh retained kernel storage error metrics for Prometheus";
          wantedBy = ["timers.target"];
          timerConfig = {
            OnBootSec = "30s";
            OnUnitActiveSec = "60s";
            AccuracySec = "5s";
          };
        };
        homelab-systemd-metrics = {
          description = "Refresh systemd resource metrics for Prometheus";
          wantedBy = ["timers.target"];
          timerConfig = {
            OnBootSec = "30s";
            OnUnitActiveSec = "60s";
            AccuracySec = "5s";
          };
        };

        cliproxyapi-readiness-probe = {
          description = "Probe CLIProxyAPI readiness for Prometheus";
          wantedBy = ["timers.target"];
          timerConfig = {
            OnBootSec = "1m";
            OnUnitActiveSec = "60s";
            AccuracySec = "1s";
            RandomizedDelaySec = "5s";
          };
        };

        homelab-host-heartbeat = lib.mkIf (monitoringCfg.hostHeartbeatUrlFile != null) {
          description = "Signal Kim availability to an external dead-man monitor";
          wantedBy = ["timers.target"];
          timerConfig = {
            OnBootSec = "2m";
            OnUnitActiveSec = "5m";
            AccuracySec = "30s";
          };
        };
      };

      services = {
        homelab-storage-kernel-metrics = {
          description = "Export retained kernel storage errors for Prometheus";
          serviceConfig = {
            Type = "oneshot";
            ExecStart = lib.getExe storageKernelMetrics;
            TimeoutStartSec = "45s";
            CapabilityBoundingSet = [""];
            NoNewPrivileges = true;
            PrivateDevices = true;
            PrivateNetwork = true;
            PrivateTmp = true;
            ProtectHome = true;
            ProtectSystem = "strict";
            RestrictAddressFamilies = ["AF_UNIX"];
            ReadWritePaths = [nodeExporterTextfileDirectory];
          };
        };
        homelab-systemd-metrics = {
          description = "Export systemd resource metrics for Prometheus";
          serviceConfig = {
            Type = "oneshot";
            ExecStart = lib.getExe systemdResourceMetrics;
            NoNewPrivileges = true;
            PrivateTmp = true;
            ProtectHome = true;
            ProtectSystem = "strict";
            ReadWritePaths = [nodeExporterTextfileDirectory];
          };
        };

        # Runs as root like the sibling textfile collectors because the node
        # exporter directory is root-owned; the sandbox below leaves it with
        # no capabilities, no home, a read-only system, and loopback only.
        cliproxyapi-readiness-probe = {
          description = "Probe CLIProxyAPI readiness for Prometheus";
          after = ["cliproxyapi.service"];
          serviceConfig = {
            Type = "oneshot";
            ExecStart = lib.getExe cliProxyReadinessProbe;
            LoadCredential = [
              "${cliProxyCredentialName}:${config.sops.secrets.${cliProxyCredentialName}.path}"
            ];
            CapabilityBoundingSet = [""];
            IPAddressAllow = ["localhost"];
            IPAddressDeny = ["any"];
            NoNewPrivileges = true;
            PrivateDevices = true;
            PrivateTmp = true;
            ProtectHome = true;
            ProtectSystem = "strict";
            ReadWritePaths = [nodeExporterTextfileDirectory];
            RestrictAddressFamilies = [
              "AF_INET"
              "AF_UNIX"
            ];
          };
        };

        homelab-host-heartbeat = lib.mkIf (monitoringCfg.hostHeartbeatUrlFile != null) {
          description = "Signal Kim availability to an external dead-man monitor";
          serviceConfig = {
            Type = "oneshot";
            ExecStart = lib.getExe hostHeartbeat;
            NoNewPrivileges = true;
            PrivateDevices = true;
            PrivateTmp = true;
            ProtectHome = true;
            ProtectSystem = "strict";
          };
        };

        # ensureUsers runs in postgresql-setup, so grant privileges only after that
        # service has created the exporter role. Running this in postgresql.postStart
        # prevents PostgreSQL itself from starting on a fresh role declaration.
        postgresql-setup.postStart = lib.mkAfter ''
          ${lib.getExe' config.services.postgresql.finalPackage "psql"} -tAc 'GRANT pg_monitor TO "postgres-exporter"'
        '';
        prometheus-postgres-exporter = {
          after = ["postgresql-setup.service"];
          requires = ["postgresql-setup.service"];
        };
        alertmanager = lib.mkIf (monitoringCfg.alertWebhookUrlFile != null) {
          serviceConfig.LoadCredential = [
            "${alertWebhookCredentialName}:${monitoringCfg.alertWebhookUrlFile}"
          ];
        };
        grafana.serviceConfig.ExecStartPre = [grafanaSecretKeySetup];
        # Tailscale Serve and Grafana both reach Tempo over loopback.
        tempo.serviceConfig = {
          IPAddressAllow = ["localhost"];
          IPAddressDeny = ["any"];
        };
      };
    };
  };
}
