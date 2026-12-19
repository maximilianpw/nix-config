{
  config,
  homelab,
  inputs,
  pkgs,
  ...
}: let
  inherit (homelab.publicEndpoints) knot spindle;
  owner = "did:plc:jitjer2ho4zi3kjm7efqtdwv";
  email = "tangled@maximilian.pw";
  sopsFile = ../secrets/tangled.yaml;
  packages = inputs.tangled.packages.${pkgs.stdenv.hostPlatform.system};
in {
  custom.backup.applicationVersions = {
    knot = inputs.tangled.rev;
    spindle = inputs.tangled.rev;
  };

  sops = {
    secrets = {
      knot-master-key = {inherit sopsFile;};
      spindle-signing-key = {
        inherit sopsFile;
        restartUnits = ["spindle.service"];
      };
    };
    templates."knot.env" = {
      content = "KNOT_MASTER_KEY=${config.sops.placeholder.knot-master-key}";
      restartUnits = ["knot-rs.service"];
    };
  };

  services.tangled = {
    knot-rs = {
      enable = true;
      openFirewall = false;
      stateDir = "/srv/tangled/knot";
      environmentFile = config.sops.templates."knot.env".path;
      settings = {
        server = {
          hostname = knot.host;
          admins = [owner];
          listen_addr = "127.0.0.1:${toString knot.port}";
          ssh_listen_addr = "127.0.0.1:2222";
        };
        acl.admission = "closed";
        atproto.plc_directory = "https://plc.directory";
        contact = {inherit email;};
        # Allow existing Git checkouts to push without rewriting their history.
        git.object_format = "sha1";
        xrpc = {
          trusted_proxy_header = "cf-connecting-ip";
          trusted_proxies = ["127.0.0.1"];
        };
      };
    };

    spindle = {
      enable = true;
      server = {
        inherit owner;
        hostname = spindle.host;
        listenAddr = "127.0.0.1:${toString spindle.port}";
        admission = "closed";
        maxJobCount = 1;
      };
      contact = {inherit email;};
      keyPath = config.sops.secrets.spindle-signing-key.path;
      artifactStores = {
        disk.dir = "/var/lib/spindle/artifacts";
        s3.bucket = "";
      };
      # Cold guests fetch flake inputs before evaluating all four hosts.
      pipelines.workflowTimeout = "15m";
      pipelines.microvm = {
        imageDir = "${pkgs.linkFarm "spindle-images" {nixos = packages.spindle-nixos-image;}}";
        limits.total = {
          vcpus = 2;
          # Spindle charges runnerBufferMiB for QEMU and slirp4netns on top of guest RAM.
          memoryMiB = 4096 + 96;
          diskMiB = 24576;
        };
      };
    };
  };

  # Spindle keeps workflow secrets in SQLite alongside the job history.
  systemd.services.spindle.serviceConfig.StateDirectoryMode = "0700";
}
