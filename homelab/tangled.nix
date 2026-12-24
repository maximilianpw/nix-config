{
  config,
  homelab,
  inputs,
  lib,
  pkgs,
  ...
}: let
  inherit (homelab.publicEndpoints) knot spindle;
  owner = "did:plc:jitjer2ho4zi3kjm7efqtdwv";
  email = "tangled@maximilian.pw";
  sopsFile = ../secrets/tangled.yaml;
  atticSecrets = ../secrets/spindle-attic.yaml;
  atticPort = homelab.services.atticd.endpoint.port;
  atticAddress = "127.0.0.1:${toString atticPort}";
  atticUrl = homelab.loopbackUrl atticPort;
  packages = inputs.tangled.packages.${pkgs.stdenv.hostPlatform.system};

  guest = {
    vcpus = 4;
    memoryMiB = 8 * 1024;
    diskMiB = 32 * 1024;
  };
  # Spindle charges runnerBufferMiB for QEMU and slirp4netns per guest.
  slot = guest // {memoryMiB = guest.memoryMiB + 96;};
  image = packages.spindle-nixos-image.override (args: {
    inherit (guest) vcpus memoryMiB;
    # The image takes disk sizes from the guest's NixOS volume definitions.
    nixosSystem = args.nixosSystem.extendModules {
      modules = [
        {
          microvm.volumes = lib.mkForce (map (volume:
            volume // lib.optionalAttrs (volume.mountPoint == "/persist") {size = guest.diskMiB;})
          args.nixosSystem.config.microvm.volumes);
        }
      ];
    };
  });
  # nightly.yml holds its VM while it waits for its pipeline's checks, so the vCPU
  # total fits one check beside it and never two checks.
  nightlyVcpus = 2;
in {
  custom.backup.applicationVersions = {
    atticd = config.services.atticd.package.version;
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
      spindle-oidc-key = {
        sopsFile = ../secrets/spindle-oidc.yaml;
        restartUnits = ["spindle.service"];
      };
      spindle-attic-key = {
        sopsFile = atticSecrets;
        restartUnits = ["spindle.service"];
      };
      # Only the public half of Spindle's JWT signing key goes to Attic.
      atticd-environment = {
        sopsFile = atticSecrets;
        restartUnits = ["atticd.service"];
      };
    };
    templates."knot.env" = {
      content = "KNOT_MASTER_KEY=${config.sops.placeholder.knot-master-key}";
      restartUnits = ["knot-rs.service"];
    };
  };

  services.atticd = {
    enable = true;
    # Spindle's eviction worker needs Tangled's delete-paths endpoint.
    package = packages.attic-server;
    environmentFile = config.sops.secrets.atticd-environment.path;
    settings = {
      listen = atticAddress;
      allowed-hosts = [atticAddress];
      api-endpoint = "${atticUrl}/";
      require-proof-of-possession = true;
      # Spindle evicts paths; Attic reclaims the unreferenced chunks.
      garbage-collection.interval = "1 hour";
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
          ssh_listen_addr = "127.0.0.1:${toString homelab.knotSsh.port}";
        };
        acl.admission = "closed";
        atproto.plc_directory = "https://plc.directory";
        contact = {inherit email;};
        # Allow existing Git checkouts to push without rewriting their history.
        git.object_format = "sha1";
        # Tangled's web UI reads private repos through the mirror, including a copy of Git history.
        sync.indexers = [
          {
            did = "did:web:mirror.tangled.network";
            lxm = [
              "com.atproto.repo.describeRepo"
              "com.atproto.repo.getRecord"
              "com.atproto.repo.listRecords"
              "com.atproto.sync.getLatestCommit"
              "com.atproto.sync.getRepo"
              "org.tangled.space.listRepoOps"
              "org.tangled.space.listSpaces"
              "org.tangled.git.uploadPack"
            ];
          }
        ];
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
        # Counts pipelines. Two nightlies at once would leave no room for a check.
        maxJobCount = 1;
      };
      contact = {inherit email;};
      keyPath = config.sops.secrets.spindle-signing-key.path;
      oidc = {
        issuer = spindle.url;
        keyPath = config.sops.secrets.spindle-oidc-key.path;
      };
      artifactStores = {
        disk.dir = "/var/lib/spindle/artifacts";
        s3.bucket = "";
      };
      # Use the pool budget rather than the default 5 GiB per-user quota.
      quota.user.cacheStorageMiB = 0;
      pipelines = {
        nixCache = {
          # Enabling the guest proxy replaces Nix's default substituters.
          readUrls = ["https://cache.nixos.org"];
          attic = {
            url = atticUrl;
            keyPath = config.sops.secrets.spindle-attic-key.path;
            maxMiB = 100 * 1024;
            runUploadMiB = 8 * 1024;
          };
        };
        # Nightly waits for five checks that run one at a time, then deploys.
        workflowTimeout = "90m";
        microvm = {
          imageDir = "${pkgs.linkFarm "spindle-images" {
            nixos = image;
            nixos-nightly = image.override {vcpus = nightlyVcpus;};
          }}";
          limits.workflow = slot;
          limits.total = {
            vcpus = guest.vcpus + nightlyVcpus;
            memoryMiB = 2 * slot.memoryMiB;
            diskMiB = 2 * slot.diskMiB;
          };
        };
      };
    };
  };

  systemd.services.atticd.serviceConfig.StateDirectoryMode = "0700";
  systemd.services.spindle = {
    wants = ["atticd.service"];
    after = ["atticd.service"];
    # Spindle keeps workflow secrets in SQLite alongside the job history.
    serviceConfig.StateDirectoryMode = "0700";
  };
}
