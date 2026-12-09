{
  config,
  pkgs,
  lib,
  purr,
  inputs,
  host,
  namespace,
  catteryNs,
  ...
}:
let
  hydra = inputs.hosts-secrets.lib.settings.hydra;
  certificate = inputs.hosts-secrets.lib.settings.certificates.home;
  graftDomain = inputs.hosts-secrets.lib.settings.domains.graft;
  hostsSecretsPkgs = inputs.hosts-secrets.packages.${pkgs.stdenv.hostPlatform.system};

  # Hydra project and jobset that build this flake.
  hydraProject = "nix-config";
  hydraJobset = "main";

  # Start sync units when Hydra finishes the matching jobs.
  hydraEventRoutes = [
    {
      name = "nixos-images";
      jobRegex = "^images\\.";
      unit = "sync-images.service";
      debounceSeconds = 20;
    }
    {
      name = "sync-nas-packages";
      jobRegex = "^packages\\.x86_64-linux\\.sync-nas-packages$";
      unit = "sync-nas-packages.service";
      debounceSeconds = 5;
    }
  ];
  hydraEventUnits = map (route: route.unit) hydraEventRoutes;
  hydraEventRouterConfig = pkgs.writeText "hydra-event-router.json" (
    builtins.toJSON {
      stateFile = "/var/lib/hydra-event-router/state.json";
      # Fallback for routes without their own debounceSeconds.
      debounceSeconds = 20;
      routes = map (
        route:
        route
        // {
          project = hydraProject;
          jobset = hydraJobset;
        }
      ) hydraEventRoutes;
    }
  );

  # Runs as root before the router starts: wait for PostgreSQL, then give the
  # router role read access to only the tables its build query uses.
  hydraEventRouterDbSetup = pkgs.writeShellApplication {
    name = "hydra-event-router-db-setup";
    runtimeInputs = [
      config.services.postgresql.package
      pkgs.coreutils
      pkgs.util-linux
    ];
    text = ''
      as_postgres() {
        setpriv --reuid=postgres --regid=postgres --init-groups -- "$@"
      }

      for _ in $(seq 60); do
        if as_postgres pg_isready --quiet --host=/run/postgresql; then
          break
        fi
        sleep 1
      done
      as_postgres pg_isready --host=/run/postgresql

      as_postgres psql --no-psqlrc --set=ON_ERROR_STOP=1 --host=/run/postgresql --dbname=hydra <<'SQL'
      DO $$
      BEGIN
        IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'hydra-events') THEN
          CREATE ROLE "hydra-events" LOGIN;
        END IF;
      END
      $$;
      GRANT CONNECT ON DATABASE hydra TO "hydra-events";
      GRANT USAGE ON SCHEMA public TO "hydra-events";
      GRANT SELECT ON TABLE builds, jobsets, buildoutputs TO "hydra-events";
      SQL
    '';
  };

  # Image jobs as exposed by this flake's `images` output: one per
  # host/format pair from self's host registry, so stale jobs (e.g. removed
  # hosts or renamed formats still present in Hydra's history) are ignored.
  imageJobsList = lib.flatten (
    lib.mapAttrsToList (
      host: meta: map (fmt: "images.${host}.${fmt}") (meta.images or [ ])
    ) purr.systemMetas
  );

  # sync-images stages, in order: Hydra images -> distro torrents -> PVE storage.
  syncImagesConfig = pkgs.writeText "sync-images.json" (
    builtins.toJSON {
      hydra = {
        url = "http://localhost:3000";
        project = hydraProject;
        jobset = hydraJobset;
        jobs = imageJobsList;
        destDir = "/tank/home-resources/Linux/NixOS";
        # Mirrors the jobset keepnr.
        keep = 3;
      };
      # QBT_URL, QBT_USERNAME, and QBT_PASSWORD come from the EnvironmentFile.
      qbittorrent = {
        url = "https://${inputs.hosts-secrets.lib.settings.domains.qbt}";
        category = "linux-iso";
      };
      distros = [
        {
          provider = "debian";
          destDir = "/tank/home-resources/Linux/Debian";
          # The same directory inside the qBittorrent container.
          savePath = "/downloads/Linux/Debian";
          arches = [
            "amd64"
            "arm64"
          ];
          variants = [
            "netinst"
            "DVD-1"
          ];
          # Keep only the newest point release of each major/arch/variant.
          retention = "latest-per-major";
        }
        {
          provider = "proxmox";
          enabled = true;
          destDir = "/tank/home-resources/Linux/ProxmoxVE";
          # The same directory inside the qBittorrent container.
          savePath = "/downloads/Linux/ProxmoxVE";
          # Only the newest release is fetched. Older majors are never backfilled.
          products = [ "proxmox-ve" ];
          arches = [ "amd64" ];
          # Keep the newest point release of each product/major/arch, so hand-placed
          # older majors (6.4, 8.2) and other products (PBS, PMG) are never pruned.
          retention = "latest-per-major";
        }
      ];
      pve = {
        isoSources = [
          "/tank/home-resources/Linux"
          "/tank/home-resources/Windows"
        ];
        isoDir = "/tank/home-infra/images/template/iso";
        lxcSourceDir = "/tank/home-resources/Linux/LXC-Templates";
        cacheDir = "/tank/home-infra/images/template/cache";
        nixosDir = "/tank/home-resources/Linux/NixOS";
      };
    }
  );

  # sync-images reads the qBittorrent WebUI credentials from this agenix secret.
  qbtEnvSecret = "qbittorrent/env/sync-images.env";
in
{
  ${catteryNs} = {
    secrets.hosts.global.files.${qbtEnvSecret} = { };

    services = {
      docker.enable = true;
      wg-quick.configNames = inputs.hosts-secrets.lib.settings.wireguard.configNames.${host} or [ ];
      vscode-server.enable = true;
      target.useWizard = true;
      samba.useWizard = true;
      nfs.useWizard = true;
      syncoid = {
        interval = "hourly";
        commands = {
          "fast" = {
            target = "tank/serv-backups";
            recursive = true;
          };
        };
        commonArgs = [
          "--no-sync-snap"
          "--delete-target-snapshots"
        ];
      };
      sanoid = {
        useWizard = true;
        interval = "*:0,15,30,45";
        datasets = {
          "fast" = {
            recursive = true;
          };
          "tank/serv-backups" = {
            recursive = true;
          };
          "tank/home-photos" = {
            recursive = true;
          };
          "tank/home-resources" = {
            recursive = true;
          };
          "tank/home-archives" = {
            recursive = true;
          };
          "tank/home-infra" = {
            recursive = true;
          };
        };
      };
      postgresql = {
        enable = true;
        package = pkgs.postgresql_19;
        dataDir = "/fast/serv-apps/postgresql/data";
      };
      openssh.settings = {
        StreamLocalBindUnlink = true;
      };
      hydra = {
        enable = true;
        cacheSigningKey.enable = true;
        hydraURL = "https://${inputs.hosts-secrets.lib.settings.domains.hydra}";
        notificationSender = lib.${namespace}.host.email.address;
        useSubstitutes = true;
        minimumDiskFree = 20;
        minimumDiskFreeEvaluator = 10;
        queueRunner = {
          # Upstream defaults to [::1] (loopback only); remote hydra-builder
          # agents need a listener on all interfaces. TCP 50051 is opened in
          # the firewall below; it is not forwarded to the internet.
          grpc.address = "[::]";
        };
        evaluatorSettings = {
          allow_import_from_derivation = true;
        };
        extraOptions = {
          maxServers = 8;
        };
        extraConfig = ''
          max_output_size = 17179869184
        '';
      };
      hydra-builder = {
        enable = true;
        queueRunnerAddr = "http://127.0.0.1:${toString hydra.queueRunner.port}";
        settings = hydra.builders.home-infra-nas;
      };
    };
  };

  systemd = {
    services.traefik-cert-reload = {
      description = "Restart Traefik after the Graft certificate is updated";
      wantedBy = [ "multi-user.target" ];
      after = [ "docker.service" ];
      serviceConfig = {
        Type = "oneshot";
        RemainAfterExit = true;
        ExecStart = "${pkgs.docker}/bin/docker restart traefik";
      };
    };

    # Pull the newest Hydra NixOS images, queue the newest Debian ISO torrents
    # in qBittorrent (keeping one point release per major line), then reflink
    # images and LXC templates into PVE storage and drop stale copies there.
    services.sync-images = {
      description = "Sync Hydra images, distro ISO torrents, and PVE image storage";
      after = [
        "zfs.target"
        "network-online.target"
      ];
      wants = [ "network-online.target" ];
      wantedBy = [ "multi-user.target" ];
      # Never write into an empty mount point stub when the pool is missing.
      unitConfig = {
        RequiresMountsFor = [
          "/tank/home-resources"
          "/tank/home-infra/images"
        ];
        ConditionPathIsDirectory = [
          "/tank/home-resources/Linux"
          "/tank/home-infra/images/template"
        ];
      };
      serviceConfig = {
        Type = "oneshot";
        # QBT_USERNAME / QBT_PASSWORD (and optionally QBT_URL), decrypted by agenix.
        EnvironmentFile = [ config.${catteryNs}.secrets.hosts.global.files.${qbtEnvSecret}.path ];
        ExecStart = "${hostsSecretsPkgs.sync-images}/bin/sync-images --config ${syncImagesConfig}";
      };
    };
    timers.sync-images = {
      description = "Daily sync of Hydra images, distro torrents, and PVE image storage";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "*-*-* 00:30:00";
        Persistent = true;
      };
    };

    # Mirror the Windows package catalog straight into the local tank pool.
    services.sync-nas-packages = {
      description = "Mirror Windows packages into home-resources";
      after = [
        "zfs.target"
        "network-online.target"
      ];
      wants = [ "network-online.target" ];
      # Never write into an empty mount point stub when the pool is missing.
      unitConfig = {
        RequiresMountsFor = [ "/tank/home-resources" ];
        ConditionPathIsDirectory = "/tank/home-resources/SystemTools";
      };
      environment = {
        NAS_LOCAL = "1";
        # Root reads the github.com token from the decrypted Nix access-tokens.
        GITHUB_TOKEN_NIX_CONF = config.${catteryNs}.nix.secrets.files.encryptedPath.target;
      };
      serviceConfig = {
        Type = "oneshot";
        ExecStart = "${hostsSecretsPkgs.sync-nas-packages}/bin/sync-nas-packages";
      };
    };
    timers.sync-nas-packages = {
      description = "Weekly catch-up for the Windows package mirror";
      wantedBy = [ "timers.target" ];
      timerConfig = {
        OnCalendar = "weekly";
        Persistent = true;
        RandomizedDelaySec = "30m";
      };
    };

    # Listen for Hydra build_finished notifications and start the sync units.
    services.hydra-event-router = {
      description = "Start sync units when Hydra finishes matching jobs";
      after = [
        "postgresql.service"
        "hydra-init.service"
      ];
      wants = [ "postgresql.service" ];
      wantedBy = [ "multi-user.target" ];
      serviceConfig = {
        User = "hydra-events";
        Group = "hydra-events";
        StateDirectory = "hydra-event-router";
        StateDirectoryMode = "0750";
        ExecStartPre = "+${hydraEventRouterDbSetup}/bin/hydra-event-router-db-setup";
        ExecStart = "${hostsSecretsPkgs.hydra-event-router}/bin/hydra-event-router --config ${hydraEventRouterConfig}";
        Restart = "always";
        RestartSec = "5s";

        # PostgreSQL peer auth and the D-Bus system bus are both Unix sockets
        # under /run, which stays reachable read-only with ProtectSystem.
        UMask = "0077";
        CapabilityBoundingSet = "";
        NoNewPrivileges = true;
        PrivateTmp = true;
        PrivateDevices = true;
        ProtectSystem = "strict";
        ProtectHome = true;
        ProtectClock = true;
        ProtectHostname = true;
        ProtectControlGroups = true;
        ProtectKernelLogs = true;
        ProtectKernelModules = true;
        ProtectKernelTunables = true;
        RestrictAddressFamilies = [ "AF_UNIX" ];
        RestrictNamespaces = true;
        RestrictRealtime = true;
        RestrictSUIDSGID = true;
        LockPersonality = true;
        IPAddressDeny = "any";
        SystemCallArchitectures = "native";
        SystemCallFilter = [
          "@system-service"
          "~@privileged"
        ];
      };
    };
  };

  users.groups.hydra-events = { };
  users.users.hydra-events = {
    isSystemUser = true;
    group = "hydra-events";
  };

  # The router may only start its own sync units, nothing else.
  security.polkit = {
    enable = true;
    extraConfig = ''
      polkit.addRule(function(action, subject) {
        var units = ${builtins.toJSON hydraEventUnits};
        if (
          action.id == "org.freedesktop.systemd1.manage-units"
          && subject.user == "hydra-events"
          && action.lookup("verb") == "start"
          && units.indexOf(action.lookup("unit")) >= 0
        ) {
          return polkit.Result.YES;
        }
      });
    '';
  };

  users.groups.resource = { };
  users.groups.shared = { };
  users.groups.archives = { };

  users.users.resource = {
    isSystemUser = true;
    group = "resource";
  };
  users.users.shared = {
    isSystemUser = true;
    group = "shared";
  };
  users.users.archives = {
    isSystemUser = true;
    group = "archives";
  };

  # Persist deploy/watchdog logs across reboots (impermanence keeps /var/log).
  services.journald.settings.Journal.Storage = "persistent";

  ${namespace} = {
    services.graft-agent = {
      enable = true;
      serverUrl = "https://${graftDomain}";
      certs.${certificate} = {
        group = "root";
        reloadServices = [ "traefik-cert-reload.service" ];
      };
    };

    firewall = {
      ports = [
        80
        443
      ];
      # Hydra queue-runner gRPC for remote hydra-builder agents.
      tcpPorts = [ 50051 ];
      extraCommands = ''
        iptables -I nixos-fw 1 -i br-+ -p tcp --dport 3000 -j ACCEPT
        iptables -I nixos-fw 1 -i docker0 -p tcp --dport 3000 -j ACCEPT
      '';
    };
  };
}
