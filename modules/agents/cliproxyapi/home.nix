{
  config,
  homeFiles,
  inputs,
  isDarwin,
  lib,
  osConfig,
  pkgs,
  ...
}: let
  cliProxy = import ./config.nix;
  agentConfigDirectory = ../../../users/maxpw/files/editable/agents;
  useLocalProxy = config.custom.cliproxyapi.endpoint == "local";
  proxyBaseUrl =
    if useLocalProxy
    then cliProxy.baseUrl
    else cliProxy.publicBaseUrl;
  proxyApiKeyPath =
    if useLocalProxy
    then cliProxy.localApiKeyPath
    else cliProxy.publicApiKeyPath;
  # Kim reads its own loopback quota endpoint; other hosts use the public one.
  quotaUrl =
    if useLocalProxy
    then "${cliProxy.quotaBaseUrl}/quota/v1"
    else "${cliProxy.publicBaseUrl}/quota/v1";
  quotaPackage = inputs.fleet.packages.${pkgs.stdenv.hostPlatform.system}.cliproxy-quota;
  proxyApiKey = "{env:CLIPROXYAPI_API_KEY}";
  exportProxyApiKey = "export CLIPROXYAPI_API_KEY=\"$(${pkgs.coreutils}/bin/cat ${lib.escapeShellArg proxyApiKeyPath})\"";
  jsonFormat = pkgs.formats.json {};
  grokModel = "grok-4.6";

  # Keep older IDs available to resume sessions pinned to them.
  otherGptModels = {
    "gpt-6.2-astra" = "GPT-6.2 Astra";
    "gpt-6.1-sol" = "GPT-6.1 Sol";
    "gpt-6.1-terra" = "GPT-6.1 Terra";
    "gpt-6-luna" = "GPT-6 Luna";
  };
  # Proxy access works on hosts without a Claude Agent login.
  routedModels = {
    "gpt-6.3-astra" = "GPT-6.3 Astra";
    "gpt-6.2-sol" = "GPT-6.2 Sol";
    "claude-opus-5-6" = "Claude Opus 5.6";
    "claude-opus-5-5" = "Claude Opus 5.5";
    "claude-fable-5-2" = "Claude Fable 5.2";
  };
  efforts = ["low" "medium" "high" "xhigh" "max"];
  openCodeModel = {
    name,
    inputModalities,
    contextLength,
    outputLength,
  }: {
    inherit name;
    capabilities = {
      tools = true;
      input = inputModalities;
      output = ["text"];
    };
    limit = {
      context = contextLength;
      output = outputLength;
    };
  };
  openCodeModels =
    lib.mapAttrs (id: displayName:
      lib.recursiveUpdate (openCodeModel {
        name = "${displayName} via CLIProxyAPI";
        inputModalities = ["text" "image"];
        contextLength = 272000;
        outputLength = 128000;
      }) (lib.optionalAttrs (builtins.hasAttr id routedModels) {
        # OpenCode run can omit the default model's variant on the wire.
        body.reasoning_effort =
          if id == "gpt-6.2-sol"
          then "medium"
          else "high";
        capabilities.reasoning = {
          supported = true;
          effort = efforts;
        };
        variants =
          map (effort: {
            id = effort;
            body.reasoning_effort = effort;
          })
          efforts;
      }))
    (otherGptModels // routedModels)
    // builtins.listToAttrs (map (model:
      lib.nameValuePair "${cliProxy.openCodeZen.prefix}/${model.id}" (openCodeModel {
        name = "${model.displayName} via OpenCode Zen";
        inherit (model) inputModalities contextLength outputLength;
      }))
    cliProxy.openCodeZen.chatModels);

  opencodeConfig = assert lib.assertMsg (routedModels ? ${cliProxy.defaultModel}) "OpenCode must list the default ChatGPT model ${cliProxy.defaultModel}";
    lib.recursiveUpdate
    (builtins.fromJSON (builtins.readFile (agentConfigDirectory + "/opencode/cliproxyapi.json")))
    {
      model = "cliproxyapi/${cliProxy.defaultModel}#high";
      # Skills that need OpenCode's Code Mode agents (cliproxyapi.json enables
      # them); modules/agents/agent-tools/skills.nix keeps them from other harnesses.
      skills = ["${(import ../agent-tools/npins).agent-skills}/opencode-skills"];
      providers.cliproxyapi = {
        settings = {
          baseURL = "${proxyBaseUrl}/v1";
          apiKey = proxyApiKey;
        };
        models = openCodeModels;
      };
      # Crypt.app is installed by hand on macOS, outside Homebrew and Nix.
      mcp.servers = lib.optionalAttrs isDarwin {
        vev-standards = {
          type = "remote";
          inherit (config.agents.defaults.mcpServers.vev-standards) url;
        };
        inbox = {
          type = "local";
          command = [
            "/Applications/Crypt.app/Contents/Helpers/inboxctl"
            "--profile"
            "${config.home.homeDirectory}/Library/Application Support/ly.anoma.inbox/profile"
            "mcp"
            "--client"
            "opencode"
          ];
        };
      };
    };

  grokProxyModel = "cliproxyapi-${grokModel}";
  grokConfig = builtins.readFile (agentConfigDirectory + "/grok/config.toml");
  grokProxyConfig =
    lib.replaceStrings
    ["default = \"${grokModel}\"" "web_search = \"${grokModel}\""]
    ["default = \"${grokProxyModel}\"" "web_search = \"${grokProxyModel}\""]
    grokConfig
    + ''

      [model."${grokProxyModel}"]
      model = "${grokModel}"
      base_url = "${proxyBaseUrl}/v1"
      name = "Grok 4.6 via CLIProxyAPI"
      api_backend = "chat_completions"
      env_key = "CLIPROXYAPI_API_KEY"
      context_window = 500000
    '';

  unsetSecrets = ''
    while IFS= read -r name; do
      if [[ ''${name^^} == *@(KEY|SECRET|TOKEN)* ]]; then unset "$name"; fi
    done < <(compgen -e)'';

  # Grok 2.0.15 refuses to start with [shell_environment_policy], which kept
  # secrets from its commands. It also runs them in zsh when $SHELL is Fish.
  grokWrapper = {
    program = lib.getExe pkgs.grok;
    hideSecrets = true;
    env.SHELL = lib.getExe pkgs.bashInteractive;
  };

  mkWrapper = {
    program,
    needsProxyKey ? false,
    hideSecrets ? false,
    env ? {},
    args ? [],
  }: let
    envValue = name: value:
      if builtins.isString value
      then lib.escapeShellArg value
      else if value ? fromEnv
      then "\"$" + value.fromEnv + "\""
      else "\"\${${name}-${value.unlessSet}}\"";
  in {
    executable = true;
    text = lib.concatLines (
      ["#!${pkgs.bash}/bin/bash"]
      ++ lib.optional hideSecrets unsetSecrets
      ++ lib.optional needsProxyKey exportProxyApiKey
      ++ lib.mapAttrsToList (name: value: "export ${name}=${envValue name value}") env
      ++ ["exec ${lib.escapeShellArgs ([program] ++ args)} \"$@\""]
    );
  };

  claudeCode = lib.getExe pkgs.claude-code;
  anthropicProxyEnv = {
    ANTHROPIC_BASE_URL = proxyBaseUrl;
    ANTHROPIC_AUTH_TOKEN.fromEnv = "CLIPROXYAPI_API_KEY";
  };
  # Restore Claude's bundled + system CA default before the Nix package's
  # system-only fallback; macOS's system store alone can miss public roots.
  claudeCertStore.CLAUDE_CODE_CERT_STORE.unlessSet = "bundled,system";
  codexOverrides = lib.concatMap (override: ["-c" override]);
  # Leave ~/.codex/config.toml writable for MCP registration, trust and UI state.
  codexDefaults = codexOverrides [
    "model=${builtins.toJSON cliProxy.defaultModel}"
    ''model_reasoning_effort="high"''
    "features.code_mode=true"
    ''approval_policy="on-request"''
    ''approvals_reviewer="auto_review"''
    ''default_permissions=":workspace"''
    ''tui.status_line=["model-with-reasoning","approval-mode","context-remaining","current-dir","git-branch"]''
    ''tui.terminal_title=["spinner","project","task-progress"]''
    ''cli_auth_credentials_store="file"''
    ''mcp_oauth_credentials_store="file"''
  ];

  # These shadow the package binaries of the same name so every agent CLI
  # defaults to the proxy; *-direct keeps first-party access for diagnosis.
  wrappers = {
    claude = {
      program = claudeCode;
      needsProxyKey = true;
      env = anthropicProxyEnv // claudeCertStore // {CLAUDE_CODE_MAX_CONTEXT_TOKENS = "272000";};
    };
    claude-direct = {
      program = claudeCode;
      env = claudeCertStore;
    };
    codex = {
      program = lib.getExe pkgs.codex;
      needsProxyKey = true;
      args =
        codexDefaults
        ++ codexOverrides [
          ''model_provider="cliproxyapi"''
          ''model_providers.cliproxyapi.name="CLIProxyAPI"''
          "model_providers.cliproxyapi.base_url=${builtins.toJSON "${proxyBaseUrl}/v1"}"
          ''model_providers.cliproxyapi.env_key="CLIPROXYAPI_API_KEY"''
          ''model_providers.cliproxyapi.wire_api="responses"''
        ];
    };
    codex-direct = {
      program = lib.getExe pkgs.codex;
      args = codexDefaults;
    };
    grok =
      grokWrapper
      // {
        needsProxyKey = true;
        env = grokWrapper.env // {GROK_HOME = "${config.home.homeDirectory}/.grok-cliproxyapi";};
      };
    grok-direct = grokWrapper // {args = ["--model" grokModel];};
    cliproxyapi-util.program = lib.getExe' quotaPackage "cliproxyapi-util";
    pi-direct = {
      program = lib.getExe pkgs.pi;
      args = ["--provider" "openai-codex" "--model" cliProxy.defaultModel];
    };
    opencode = {
      program = lib.getExe pkgs.opencode2;
      needsProxyKey = true;
      # Claude Agent runs Claude Code; use the proxy `claude` wrapper so it
      # draws on the proxy's subscription pool. The background server keeps
      # the environment of the launch that started it. Claude Agent IDs
      # appear only after a one-time `opencode auth login claude-agent`,
      # which OpenCode keeps in its state, not in this config.
      env.OPENCODE_CLAUDE_PATH = "${config.home.homeDirectory}/.local/bin/claude";
    };
  };

  # The desktop app starts the shared background server with a copy of its
  # bundled CLI that it stages here, and reuses a staged copy that exists.
  # Staging the wrapper instead gives a server the app starts the same proxy
  # key and Claude path as one the terminal starts, so both share it. The
  # app replaces a running server of another version, hence the assertion.
  # Only hosts that install the app get the wrapper, which pulls it into the
  # closure.
  opencodeDesktop = pkgs.opencode2-desktop;
  opencodeDesktopInstalled = lib.elem opencodeDesktop (config.home.packages ++ osConfig.environment.systemPackages);
  opencodeDesktopCli = let
    # The app names the staging directory after Electron's process.arch.
    electronArch = {
      x86_64 = "x64";
      aarch64 = "arm64";
    };
    arch = electronArch.${pkgs.stdenv.hostPlatform.parsed.cpu.name};
    staged =
      if isDarwin
      then {
        dataDirectory = "Library/Application Support/ai.opencode.desktop";
        program = "${opencodeDesktop}/Applications/OpenCode 2.app/Contents/Resources/opencode-cli";
      }
      else {
        dataDirectory = ".config/ai.opencode.desktop";
        program = "${opencodeDesktop}/libexec/opencode2-desktop/resources/opencode-cli";
      };
  in
    assert lib.assertMsg (opencodeDesktop.version == pkgs.opencode2.version)
    "opencode2-desktop ${opencodeDesktop.version} and opencode2 ${pkgs.opencode2.version} would replace each other's background server"; {
      "${staged.dataDirectory}/cli/${opencodeDesktop.version}-${arch}/opencode-cli" =
        mkWrapper (wrappers.opencode // {inherit (staged) program;})
        // {force = true;};
    };
in {
  options.custom.cliproxyapi.endpoint = lib.mkOption {
    type = lib.types.enum ["local" "public"];
    default = "public";
    description = "Which CLIProxyAPI the agent CLIs talk to: the loopback server on this host, or Kim's public endpoint.";
  };

  config.agents.opencode.files = {
    "opencode.json" = jsonFormat.generate "opencode.json" opencodeConfig;
    "cli.json" = homeFiles.mkRepoSource config.home.homeDirectory "users/maxpw/files/editable/agents/opencode/cli.json";
    "cliproxy-quota" = homeFiles.mkRepoSource config.home.homeDirectory "modules/agents/cliproxyapi/opencode-quota";
  };

  config.home = {
    # Grok's sandbox rejects a config.toml that is a symlink, so install copies.
    # After linkGeneration, which removes the links of older generations.
    activation.grokConfig = lib.hm.dag.entryAfter ["linkGeneration"] ''
      run install -D -m 600 ${pkgs.writeText "grok-config.toml" grokConfig} "$HOME/.grok/config.toml"
      run install -D -m 600 ${pkgs.writeText "grok-proxy-config.toml" grokProxyConfig} "$HOME/.grok-cliproxyapi/config.toml"
    '';

    sessionVariables = {
      CLIPROXYAPI_ROOT_URL = proxyBaseUrl;
      CLIPROXYAPI_API_KEY_FILE = proxyApiKeyPath;
      # pi-claude-code injects its own relay as ANTHROPIC_BASE_URL; the
      # proxy-default `claude` wrapper would overwrite it.
      PI_CLAUDE_CODE_COMMAND = "${config.home.homeDirectory}/.local/bin/claude-direct";
    };

    file =
      {
        ".config/cliproxyapi/client.json" = {
          force = true;
          source = jsonFormat.generate "cliproxyapi-client.json" {
            rootUrl = proxyBaseUrl;
            inherit quotaUrl;
            apiKeyFile = proxyApiKeyPath;
          };
        };
      }
      // lib.mapAttrs' (name: wrapper: lib.nameValuePair ".local/bin/${name}" (mkWrapper wrapper)) wrappers
      // lib.optionalAttrs opencodeDesktopInstalled opencodeDesktopCli;
  };
}
