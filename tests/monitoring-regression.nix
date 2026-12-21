{
  config,
  extendModules,
  lib,
  pkgs,
}: let
  expect = import ./lib/expect.nix {inherit lib;};
  alerts = builtins.listToAttrs (map (rule: lib.nameValuePair rule.alert rule) (
    builtins.filter (rule: rule ? alert) (lib.concatMap (group: group.rules) config.homelab.monitoring.ruleGroups)
  ));
  homelab = import ../homelab/inventory {inherit lib;};
  prometheus = config.services.prometheus;
  inherit (prometheus) alertmanager exporters;
  grafana = config.services.grafana;
  datasource = builtins.head grafana.provision.datasources.settings.datasources;
  tempo = config.services.tempo.settings;
  tempoEndpoint = homelab.services.tempo.endpoint;
  tempoDatasource = lib.findFirst (source: source.uid == "tempo") null grafana.provision.datasources.settings.datasources;
  homeDashboardPath = grafana.settings.dashboards.default_home_dashboard_path;
  dashboardPanels = file: (builtins.fromJSON (builtins.readFile file)).panels;
  scrapeTargets = name:
    (builtins.head (builtins.head (builtins.filter (scrape: scrape.job_name == name) prometheus.scrapeConfigs)).static_configs).targets;
  escapeRegex = lib.replaceStrings ["."] ["[.]"];
  expectedImportantUnits =
    homelab.importantSystemdUnits
    ++ lib.optionals (config.homelab.monitoring.hostHeartbeatUrlFile != null) [
      "homelab-host-heartbeat.service"
      "homelab-host-heartbeat.timer"
    ];
  systemdIncludeFlag = "--systemd.collector.unit-include=^(${lib.concatMapStringsSep "|" escapeRegex expectedImportantUnits})$";
  loopbackExporters = with exporters; [blackbox node systemd smartctl postgres];
  webhookFixturePath = "/run/secrets/test-alert-webhook";
  heartbeatFixturePath = "/run/secrets/test-host-heartbeat";
  externalMonitoring =
    (extendModules {
      modules = [
        {
          homelab.monitoring.alertWebhookUrlFile = lib.mkForce webhookFixturePath;
          homelab.monitoring.hostHeartbeatUrlFile = lib.mkForce heartbeatFixturePath;
        }
      ];
    }).config;
  externalHeartbeat = externalMonitoring.systemd.services.homelab-host-heartbeat;
  filesystemAlertTests = (pkgs.formats.yaml {}).generate "filesystem-alert-tests.yaml" {
    rule_files = prometheus.ruleFiles;
    evaluation_interval = "1m";
    tests = map (fault: {
      name = "secondary media filesystem ${fault}";
      interval = "1m";
      input_series = [
        {
          series = ''node_filesystem_readonly{mountpoint="/srv/media-secondary",fstype="ext4"}'';
          values =
            if fault == "readonly"
            then "1 1 1"
            else "0 0 0";
        }
        {
          series = ''node_filesystem_device_error{mountpoint="/srv/media-secondary",fstype="ext4"}'';
          values =
            if fault == "device-error"
            then "1 1 1"
            else "0 0 0";
        }
      ];
      alert_rule_test =
        map (rule: {
          alertname = rule.name;
          eval_time = "1m";
          exp_alerts = lib.optional (fault == rule.fault) {
            exp_labels = {
              mountpoint = "/srv/media-secondary";
              fstype = "ext4";
              severity = "critical";
            };
            exp_annotations.summary = alerts.${rule.name}.annotations.summary;
          };
        }) [
          {
            name = "HomelabFilesystemReadOnly";
            fault = "readonly";
          }
          {
            name = "HomelabFilesystemDeviceError";
            fault = "device-error";
          }
        ];
    }) ["healthy" "readonly" "device-error"];
  };
  storageAlertTests = (pkgs.formats.yaml {}).generate "storage-alert-tests.yaml" {
    rule_files = prometheus.ruleFiles;
    evaluation_interval = "1m";
    tests =
      map (scenario: {
        name = "filesystem runway ${scenario}";
        interval = "1m";
        input_series = [
          {
            series = ''node_filesystem_size_bytes{mountpoint="/",fstype="ext4"}'';
            values = "1000+0x1500";
          }
          {
            series = ''node_filesystem_avail_bytes{mountpoint="/",fstype="ext4"}'';
            values =
              if scenario == "growing"
              then "280-0.1x1500"
              else if scenario == "recovering"
              then "150+0.1x1500"
              else "280+0x1500";
          }
        ];
        alert_rule_test = [
          {
            alertname = "HomelabFilesystemFillingSoon";
            eval_time = "24h";
            exp_alerts = lib.optional (scenario == "growing") {
              exp_labels = {
                mountpoint = "/";
                fstype = "ext4";
                severity = "warning";
              };
              exp_annotations.summary = alerts.HomelabFilesystemFillingSoon.annotations.summary;
            };
          }
        ];
      }) ["healthy" "growing" "recovering"]
      ++ map (fault: {
        name = "kernel storage errors ${
          if fault
          then "present"
          else "absent"
        }";
        interval = "1m";
        input_series = [
          {
            series = ''homelab_storage_kernel_errors{kind="io_error"}'';
            values =
              if fault
              then "1+0x3"
              else "0+0x3";
          }
        ];
        alert_rule_test = [
          {
            alertname = "HomelabStorageKernelErrors";
            eval_time = "1m";
            exp_alerts = lib.optional fault {
              exp_labels.severity = "warning";
              exp_annotations.summary = alerts.HomelabStorageKernelErrors.annotations.summary;
            };
          }
        ];
      }) [false true];
  };
in
  assert expect.all "Prometheus, Alertmanager, Grafana and every exporter must bind loopback with closed firewall ports" [
    (prometheus.listenAddress == "127.0.0.1")
    (lib.all (exporter: exporter.listenAddress == "127.0.0.1" && !exporter.openFirewall) loopbackExporters)
    (alertmanager.listenAddress == "127.0.0.1")
    (!alertmanager.openFirewall)
    (grafana.settings.server.http_addr == "127.0.0.1")
    (!grafana.openFirewall)
    (tempo.server.http_listen_address == "127.0.0.1" && tempo.server.grpc_listen_address == "127.0.0.1")
    (tempo.memberlist.bind_addr == ["127.0.0.1"])
    (tempo.distributor.receivers.otlp.protocols.http.endpoint == "127.0.0.1:${toString tempoEndpoint.port}")
  ];
  assert expect.all "Grafana must query Tempo over loopback, and Tempo must serve the Determinate Nix dashboard's TraceQL metrics" [
    (tempoDatasource.url == homelab.loopbackUrl tempoEndpoint.monitorPort)
    # Row panels carry no datasource.
    (lib.all (panel: !(panel ? datasource) || panel.datasource.uid == "tempo") (dashboardPanels ../homelab/monitoring/grafana/determinate-nix.json))
    (tempo.query_frontend.metrics.max_duration == "720h")
    (tempo.overrides.defaults.compaction.block_retention == "720h")
  ];
  assert lib.assertMsg (!exporters.postgres.runAsLocalSuperUser)
  "PostgreSQL exporter must not run as the database superuser";
  assert expect.all "Grafana must accept only Tailnet identity, keep its key out of the store and serve retained dashboards" [
    (!grafana.settings."auth.anonymous".enabled)
    (!grafana.settings."auth.basic".enabled)
    (!grafana.settings.users.allow_sign_up)
    (grafana.settings."auth.proxy".whitelist == "127.0.0.1, ::1, 100.64.0.0/10, fd7a:115c:a1e0::/48")
    (grafana.settings.security.secret_key == "$__file{/var/lib/grafana/secret_key}")
    (datasource.uid == "prometheus" && datasource.url == homelab.loopbackUrl prometheus.port)
    (lib.hasPrefix "/nix/store/" homeDashboardPath && !lib.hasInfix "-source/" homeDashboardPath)
    (lib.all (panel: panel.datasource.uid == "prometheus") (
      dashboardPanels ../homelab/monitoring/grafana/kim-overview.json
      ++ dashboardPanels ../homelab/monitoring/grafana/cliproxy-quota.json
      ++ dashboardPanels ../homelab/monitoring/grafana/spindle.json
    ))
  ];
  assert expect.all "Opt-in alert delivery and heartbeat must read their URLs from runtime credentials, never the store" [
    (externalMonitoring.services.prometheus.alertmanager.configuration.receivers
      == [
        {
          name = "configured-webhook";
          webhook_configs = [
            {
              url_file = "/run/credentials/alertmanager.service/homelab-alert-webhook-url";
              send_resolved = true;
            }
          ];
        }
      ])
    (externalMonitoring.systemd.services.alertmanager.serviceConfig.LoadCredential
      == ["homelab-alert-webhook-url:${webhookFixturePath}"])
    (externalMonitoring.systemd.timers ? homelab-host-heartbeat)
  ];
  assert expect.all "Probe targets and the systemd allow-list must follow the homelab inventory" [
    (scrapeTargets "spindle" == ["127.0.0.1:9091"])
    (scrapeTargets "local-backends" == map (endpoint: endpoint.monitorUrl) (builtins.attrValues homelab.monitoredOrigins))
    (scrapeTargets "public-ingress" == map (endpoint: endpoint.publicMonitorUrl) (builtins.attrValues homelab.publicEndpoints))
    (builtins.elem systemdIncludeFlag exporters.systemd.extraFlags)
    # Backslash escapes in the unit regex produce systemd unit parser warnings.
    (!lib.hasInfix "\\" systemdIncludeFlag)
  ];
  assert lib.assertMsg (lib.all (path: builtins.elem path config.services.borgbackup.jobs.main.exclude) [
    "/var/lib/prometheus2"
    "/var/lib/private/tempo"
    "/var/lib/alertmanager"
    "/var/lib/grafana"
  ])
  "Disposable Prometheus, Tempo, Alertmanager, and Grafana state must stay excluded from Borg";
    pkgs.runCommand "monitoring-regression" {} ''
      ${config.systemd.services.tempo.serviceConfig.ExecStart} -config.verify=true
      ${lib.getExe' pkgs.prometheus.cli "promtool"} test rules ${filesystemAlertTests}
      ${lib.getExe' pkgs.prometheus.cli "promtool"} test rules ${storageAlertTests}
      cmp ${lib.escapeShellArg homeDashboardPath} ${../homelab/monitoring/grafana/kim-overview.json}
      grep -F -- 'HOMELAB_HEALTHCHECK_URL_FILE=${heartbeatFixturePath}' ${lib.escapeShellArg externalHeartbeat.serviceConfig.ExecStart}
      if grep -F -- 'cliproxyapi' ${exporters.blackbox.configFile}; then
        echo "the blackbox exporter must not carry a CLIProxyAPI module" >&2
        exit 1
      fi
      touch "$out"
    ''
