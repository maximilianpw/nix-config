{
  config,
  currentSystemName,
  homeFiles,
  hostRecord,
  inputs,
  isDarwin,
  isWSL,
  pkgs,
  lib,
  ...
}: let
  source = path: homeFiles.mkRepoSource config.home.homeDirectory "users/maxpw/files/editable/agents/${path}";

  # Skill discovery reads directories during evaluation. Discover the source
  # template, then render it at build time so Linux can evaluate Darwin.
  tangledTemplate = "${inputs.tangled}/cli/skill";
  tangledLinks = lib.filterAttrs (_: path: path == tangledTemplate) config.agents.resolved.homeSkillLinks;
  tangledSkill = pkgs.runCommand "tangled-skill" {} ''
    mkdir -p "$out"
    HOME="$TMPDIR" ${lib.getExe config.programs.tangled.package} skill show > "$out/SKILL.md"
  '';

  # Hosts used for unattended agents omit desktop tools entirely. Also
  # protect background launches on interactive clients with older Fleet.
  computerHost =
    if hostRecord.gui
    then currentSystemName
    else "joyce";
  computer = {
    command = toString (pkgs.writeShellScript "fleet-interactive-computer" ''
      if [ "''${FLEET_UNATTENDED:-}" = 1 ]; then
        echo "Desktop access is disabled for unattended work" >&2
        exit 1
      fi
      ${lib.optionalString hostRecord.linuxDesktop ''
        # Cua defaults to X11. Rex shells may lack the desktop's Wayland socket.
        export CUA_DRIVER_RS_ENABLE_WAYLAND=1
        if [ -z "''${WAYLAND_DISPLAY:-}" ]; then
          WAYLAND_DISPLAY=$(systemctl --user show-environment -o json | ${lib.getExe pkgs.jq} -er '.WAYLAND_DISPLAY // empty') || {
            echo "No Wayland display in the user session" >&2
            exit 1
          }
          export WAYLAND_DISPLAY
        fi
      ''}
      exec fleet computer ${lib.escapeShellArg computerHost}
    '');
  };
  interactive = !hostRecord.longRunningAgents;
  standardsPort = "14321";
  mcpServers =
    lib.optionalAttrs interactive {inherit computer;}
    // lib.optionalAttrs isDarwin {
      vev-standards.url = "http://127.0.0.1:${standardsPort}/mcp";
    }
    // {
      executor.url = "https://executor.maximilian.pw/mcp";
    };
in {
  imports = [inputs.agent-tools.homeModules.default];

  agents = {
    # The overlay's builds, not llm-agents' own: some are re-signed for macOS.
    packageSet = pkgs;
    defaults = {
      instructions = source "shared/AGENTS.md";
      skills.sources =
        import ./skills.nix
        // {
          # Ships with the CLI so the skill matches the installed version.
          terminal-browser = "${pkgs.terminal-browser}/lib/terminal-browser/skills/default/terminal-browser";
          tangled = tangledTemplate;
          remote-development = "${inputs.fleet}/skills/remote-development";
        };
      inherit mcpServers;
    };

    amp = {
      enable = true;
      package = pkgs.amp-cli;
      files."settings.json" = source "amp/settings.json";
    };
    claude-code = {
      enable = true;
      # Pulls the shared policy in with an @-import of ~/.config/agent-policy.
      instructions = source "claude/CLAUDE.md";
      files = {
        "settings.json" = source "claude/settings.json";
        "rules/pstack-models.md" = source "claude/rules/pstack-models.md";
      };
    };
    codex = {
      enable = true;
      # Rendered at build time so the Codex-only part can be appended.
      instructions = ../../../users/maxpw/files/editable/agents/shared/AGENTS.md;
      extraInstructions = builtins.readFile ../../../users/maxpw/files/editable/agents/codex/AGENTS.md;
    };
    # modules/agents/cliproxyapi/home.nix installs its config.toml.
    grok.enable = true;
    opencode = {
      enable = true;
      # modules/agents/cliproxyapi/home.nix provides the `opencode` command.
      package = pkgs.opencode2;
    };
    pi = {
      enable = true;
      # Pi saves /settings changes back to this file, so it links to the
      # checkout, not the store; `git diff` shows them for review.
      files."settings.json" = source "pi/settings.json";
      mcpServers =
        lib.optionalAttrs interactive {
          computer =
            computer
            // {
              settings = {
                timeout = 60;
                # tool_search declares its tools when needed instead of every prompt carrying them.
                exposure = "deferred";
                description = "Inspect and operate native applications and browsers through Cua Driver, with screenshots, accessibility snapshots, exact-target input, and state verification.";
              };
            };
        }
        // {
          executor =
            mcpServers.executor
            // {
              settings.description = "Remote executor MCP server; discover its current tool capabilities and instructions before use.";
            };
        };
      # Pi's configuration is its own repository, linked from the checkout so
      # extension development does not need a rebuild.
      configFrom = {
        path = "~/pi-config";
        fallback = pkgs.pi-config;
        # Pi keeps its model store under this name; the repository's copy
        # would make Pi write into the checkout.
        exclude = ["models-store.json"];
      };
    };
  };

  # Keep the standards endpoint independent of the Astro dev server.
  launchd.agents.vev-standards = lib.mkIf isDarwin {
    enable = true;
    config = {
      WorkingDirectory = "${config.home.homeDirectory}/Local/vev/vev-standards";
      ProgramArguments = ["${config.home.profileDirectory}/bin/node" "dist/server/entry.mjs"];
      EnvironmentVariables = {
        HOST = "127.0.0.1";
        PORT = standardsPort;
        FLEET_UNATTENDED = "1";
      };
      RunAtLoad = true;
      KeepAlive = true;
      ThrottleInterval = 30;
      ProcessType = "Background";
    };
  };

  # Hosts without system-level sops decrypt the key through Home Manager sops;
  # modules/agents/agent-tools/nixos.nix covers the others.
  sops.secrets.linear-api-key = lib.mkIf (isDarwin || isWSL) {mode = "0400";};

  home = {
    packages =
      [
        pkgs.antigravity-cli
        pkgs.cloudflared
        pkgs.executor
        pkgs.skills
        # Pi's `browser` tool (pi-config) runs it from PATH.
        pkgs.terminal-browser
      ]
      # Codex probes PATH for bwrap when the workspace sandbox is enabled.
      ++ lib.optional pkgs.stdenv.hostPlatform.isLinux pkgs.bubblewrap
      # For coding agents, not for interactive use: tools they assume every
      # Linux machine has, chosen from "command not found" errors in their
      # session logs. macOS ships most of them.
      ++ lib.optionals pkgs.stdenv.hostPlatform.isLinux [
        pkgs.bc
        # Not all of binutils, which would put a bare ld and ar on PATH.
        (pkgs.runCommand "strings-readelf" {} ''
          mkdir -p "$out/bin"
          ln -s ${pkgs.binutils-unwrapped}/bin/{strings,readelf} "$out/bin"
        '')
        pkgs.ffmpeg-headless
        pkgs.file
        # A Python `import` line pasted into a shell would otherwise start
        # ImageMagick's screenshot tool, which grabs the pointer and waits.
        (pkgs.symlinkJoin {
          name = "imagemagick-without-import";
          paths = [pkgs.imagemagick];
          postBuild = ''rm "$out/bin/import"'';
        })
        pkgs.poppler-utils # pdftotext
        pkgs.psmisc # fuser, killall
        pkgs.sqlite
        pkgs.unixtools.xxd
        # Takes precedence over the plain python3 in modules/home/dev-tools.nix.
        (lib.hiPrio (pkgs.python3.withPackages (ps: [ps.pillow ps.pyyaml])))
      ];

    sessionVariables = {
      CFPASTE_PRIVATE_ORIGIN = "https://paste.maximilian.pw";
      CFPASTE_PUBLIC_ORIGIN = "https://p.maximilian.pw";
    };

    file =
      lib.mapAttrs (_: _: {source = lib.mkForce tangledSkill;}) tangledLinks
      // {
        # Claude's CLAUDE.md imports the shared policy from here.
        ".config/agent-policy/AGENTS.md".source = source "shared/AGENTS.md";
        ".gemini/AGENTS.md".source = source "shared/AGENTS.md";
      };
  };

  # terminal-browser relinks its skill into ~/.agents/skills and each agent's
  # skills directory whenever its version changes, replacing the links above;
  # Home Manager then refuses to clobber them. Declining keeps it out.
  xdg.stateFile."terminal-browser/skills-choice".text = "no\n";
}
