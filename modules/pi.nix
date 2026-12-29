{
  pkgs,
  config,
  lib,
  ...
}:

let
  dotfiles = config.dotfiles.path;
  jsonFormat = pkgs.formats.json { };
  workPlugins = config.dotfiles.claude.enableWorkIntegrations;
  claudePluginsPackageDir = "${config.home.homeDirectory}/.pi/agent/claude-plugins";
  mkCurlInstaller = import ./lib/mk-curl-installer.nix { inherit lib pkgs; };
  theme = config.dotfiles.theme.current;

  # Catppuccin Mocha pi theme. Roles follow the Catppuccin style guide:
  # keywords Mauve, strings Green, functions Blue, types Yellow, operators Sky,
  # numbers Peach, comments and delimiters Overlay 2, active border Lavender.
  # Tool backgrounds reuse the catppuccin/delta 20% Red/Green blends.
  piThemeFile = jsonFormat.generate "pi-theme-${theme.name}.json" {
    "$schema" = "https://pi.dev/schemas/theme.schema.json";
    inherit (theme) name;
    appearance = "dark";
    vars = theme.palette;
    colors = {
      accent = "mauve";
      border = "lavender";
      borderAccent = "mauve";
      borderMuted = "overlay0";
      success = "green";
      error = "red";
      warning = "yellow";
      muted = "subtext0";
      dim = "overlay1";
      text = "text";
      thinkingText = "overlay2";
      selectedBg = "surface1";
      scrollbarTrack = "surface0";
      scrollbarThumb = "overlay1";
      searchMatchBg = "surface2";
      searchMatchText = "yellow";
      userMessageBg = "surface0";
      userMessageText = "text";
      customMessageBg = "mantle";
      customMessageText = "subtext0";
      customMessageLabel = "mauve";
      toolPendingBg = "mantle";
      toolSuccessBg = "#394545";
      toolErrorBg = "#493447";
      toolTitle = "text";
      toolOutput = "subtext0";
      mdHeading = "red";
      mdLink = "blue";
      mdLinkUrl = "overlay2";
      mdCode = "mauve";
      mdCodeBlock = "green";
      mdCodeBlockBorder = "overlay0";
      mdQuote = "subtext0";
      mdQuoteBorder = "overlay0";
      mdHr = "overlay0";
      mdListBullet = "mauve";
      toolDiffAdded = "green";
      toolDiffRemoved = "red";
      toolDiffContext = "overlay2";
      syntaxComment = "overlay2";
      syntaxKeyword = "mauve";
      syntaxFunction = "blue";
      syntaxVariable = "text";
      syntaxString = "green";
      syntaxNumber = "peach";
      syntaxType = "yellow";
      syntaxOperator = "sky";
      syntaxPunctuation = "overlay2";
      thinkingOff = "overlay0";
      thinkingMinimal = "overlay2";
      thinkingLow = "sapphire";
      thinkingMedium = "blue";
      thinkingHigh = "mauve";
      thinkingXhigh = "pink";
      thinkingMax = "red";
      bashMode = "green";
    };
    export = {
      pageBg = "base";
      cardBg = "mantle";
      infoBg = "surface0";
    };
  };

  # @tintinweb/pi-subagents agent definitions. `prompt_mode: replace` gives each
  # child a fresh prompt without AGENTS.md, so the body starts by reading them.
  # `exclude_extensions` stops each child from starting its own mcp.json servers,
  # whose tools the `ext:` allowlist below would hide anyway. Only the worker
  # keeps Ponytail's prompt. Its nested pi-extension/package.json stops
  # pi-subagents discovering the outer package name, leaving the directory
  # name as the only match. Recheck if the upstream entry point changes.
  mkPiAgent =
    name: prompt: frontmatter:
    pkgs.writeText "pi-agent-${name}.md" ''
      ---
      name: ${name}
      ${lib.trim frontmatter}
      prompt_mode: replace
      skills: false
      exclude_extensions: builtin:mcp${lib.optionalString (name != "worker") ", pi-extension"}
      ---
      First read ${config.home.homeDirectory}/.pi/agent/AGENTS.md and every AGENTS.md that applies to your working directory.

      ${prompt}
    '';

  # `tools:` narrows built-ins only; any `ext:` entry turns extension tools into
  # an allowlist, keeping codemode/MCP and todo tools out of children.
  # pi-fff overrides the built-in grep and find; they must stay listed as
  # built-ins too, because unlisted built-in names are excluded from the child.
  # Web tools are deferred (config/pi/web-search.json), so children need the
  # direct web_enable loader to activate them. pi-web-access re-adds that loader
  # in before_agent_start, after pi-subagents narrows the active set, so agents
  # without web tools would see it (uncallable) on turn 1. `disallowed_tools`
  # removes it from the child's registry, where the loader cannot re-add it.
  readOnlyTools = "read, bash, grep, find, ls, ext:pi-fff/grep, ext:pi-fff/find";
  webTools = "ext:pi-web-access/web_enable, ext:pi-web-access/web_search, ext:pi-web-access/fetch_content, ext:pi-web-access/get_search_content";

  # Default agents are disabled in config/pi/subagents.json.
  piAgentFiles = lib.mapAttrs' (
    name: agent:
    lib.nameValuePair ".pi/agent/agents/${name}.md" {
      source = mkPiAgent name (agent.mkPrompt "${config.home.homeDirectory}/.pi/agent/skills") (
        lib.concatStringsSep "\n" (
          [
            "description: ${agent.description}"
            "tools: ${readOnlyTools}${lib.optionalString agent.write ", edit, write"}${lib.optionalString agent.web ", ${webTools}"}"
          ]
          ++ lib.optional (!agent.web) "disallowed_tools: web_enable"
          ++ [
            "model: ${agent.model}"
            "thinking: ${agent.thinking}"
          ]
        )
      );
      force = true;
    }
  ) (import ./lib/subagents.nix { inherit lib config; });

  piPackages = [
    "npm:@gotgenes/pi-permission-system"
    "npm:@gotgenes/pi-anthropic-auth"
    "npm:pi-web-access"
    "npm:pi-powerline-footer"
    "npm:@ff-labs/pi-fff"
    # workflowsEnabled is false (config/pi/subagents.json), so its
    # workflow-authoring skill would only add an unusable system-prompt entry.
    {
      source = "npm:@tintinweb/pi-subagents";
      skills = [ ];
    }
    "npm:@juicesharp/rpiv-todo"
    "npm:@soulwaxx/pi-skill-autocomplete"
    # Extension only: its skills would add system-prompt entries.
    {
      source = "npm:@dietrichgebert/ponytail";
      skills = [ ];
    }
  ]
  ++ lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
    "npm:@soulwaxx/obsidian-second-brain"
  ]
  ++ lib.optionals config.dotfiles.pi.billionContext.enable [ "npm:billion-context" ]
  # Local package whose agents/ the claude-plugins extension generates, so
  # pi-subagents ranks them below every personal or project agent.
  ++ lib.optionals workPlugins [ claudePluginsPackageDir ];

  piSettings = {
    defaultProvider = config.dotfiles.pi.defaultProvider;
    defaultModel = config.dotfiles.pi.defaultModel;
    defaultThinkingLevel = "medium";
    # Explicit form of the legacy showCacheMissNotices = true, which pi
    # migrates to all four notices.
    notices = {
      cacheMisses = true;
      cacheWarming = true;
      compactionCosts = true;
      reasoningDrops = true;
    };
    # Warm prompt caches only during active runs, not for 30 idle minutes
    # between them (the "idle" default). Idle gaps are covered on personal
    # hosts by the 1-hour cache (PI_CACHE_RETENTION in host-specific/personal.nix).
    cacheWarming = "streaming";
    theme = theme.name;
    defaultTools = [
      "+codemode"
    ];
    codemode.mode = "on";
    # Local models are unused; drop the /llama command and llama.cpp provider.
    extensions = [ "-builtin:llama.cpp" ];
    # Keep analytics sharing off explicitly rather than relying on the default.
    # (pi 1.7 removed install telemetry and its enableInstallTelemetry setting.)
    enableAnalytics = false;
    # Render mermaid diagrams once complete instead of streaming partial frames.
    markdown = {
      mermaid = "final";
      codeBlockIndent = "";
    };
    tuiMode = "fullscreen";
    # Force capabilities pi may under-detect behind a multiplexer.
    # Kitty images work in Ghostty through Herdr graphics passthrough.
    outputPad = 0;
    showHardwareCursor = true;
    terminal = {
      hyperlinks = true;
      trueColor = true;
      images = "kitty";
      # OSC 9;4 tab progress (Ghostty).
      showTerminalProgress = true;
    };
    defaultProjectTrust = "ask";
    quietStartup = true;
    # Give the skill/file/command autocomplete dropdown room to browse.
    autocompleteMaxVisible = 8;
    enableSkillCommands = true;
    packages = piPackages;
    # pi-powerline-footer reads only the `powerline` key of settings.json, so
    # its config is kept in JSON and embedded here. Edits need a switch.
    # Notable choices: queue.compactPromptMode "native" keeps /compact <text> as
    # compaction instructions; cost.subscriptionDisplay "both" also shows the
    # API-equivalent cost; cache_read "session-request" shows session and last
    # request hit rates.
    powerline = lib.importJSON ../config/pi/powerline.json;
    workingVibe = "off";
  };

  # pi-only fields on top of the shared definitions (modules/mcp-servers.nix).
  piMcp.mcpServers = lib.mapAttrs (
    name: server:
    server
    // {
      exposure = "codemode";
      timeout = if name == "aws-mcp" then 300 else 60;
    }
  ) ((import ./mcp-servers.nix { inherit lib pkgs; }).mkServers config);

  # Entries are source strings or { source, <resource filters> } objects.
  piPackageSources = map (p: if builtins.isAttrs p then p.source else p) piPackages;
  piPackageNames = map (lib.removePrefix "npm:") (
    builtins.filter (lib.hasPrefix "npm:") piPackageSources
  );
  piAllowedPackagesFile = jsonFormat.generate "pi-allowed-packages.json" piPackageNames;

  # Static options live in config/pi/pi-fff.json. Database paths are added per
  # host: pi-fff does not expand ~ in them, and its automatic defaults would
  # reuse existing Neovim FFF databases.
  piFffFile = jsonFormat.generate "pi-fff.json" (
    lib.importJSON ../config/pi/pi-fff.json
    // {
      frecencyDbPath = "${config.home.homeDirectory}/.pi/agent/fff/frecency";
      historyDbPath = "${config.home.homeDirectory}/.pi/agent/fff/history";
    }
  );

  piSettingsFile = jsonFormat.generate "pi-settings.json" piSettings;
  piMcpFile = jsonFormat.generate "pi-mcp.json" piMcp;

  # billion-context proxy (macOS): launchd runs it from the copy pi installs,
  # which makes that proxy's own updater refresh it through `pi update`.
  billionContextPort = "8787";
  billionContextEntry = "${config.home.homeDirectory}/.pi/agent/npm/node_modules/billion-context/dist/index.js";
in
{
  imports = [
    { options.dotfiles.pi.billionContext.enable = lib.mkEnableOption "the billion-context pi package"; }
  ];

  # KeepAlive retries until the package exists, so a failed first install
  # recovers on the next pi start.
  launchd.agents.billion-context = lib.mkIf config.dotfiles.pi.billionContext.enable {
    enable = true;
    config = {
      ProgramArguments = [
        "${pkgs.nodejs_26}/bin/node"
        billionContextEntry
        "start"
        "--host"
        "127.0.0.1"
        "--port"
        billionContextPort
      ];
      RunAtLoad = true;
      KeepAlive = true;
      ThrottleInterval = 30;
      EnvironmentVariables = {
        PATH = "${pkgs.nodejs_26}/bin:${config.home.homeDirectory}/.local/bin:/usr/bin:/bin";
        BILI_PI_BIN = "${config.home.homeDirectory}/.local/bin/pi";
      };
      StandardErrorPath = "${config.home.homeDirectory}/Library/Logs/billion-context.log";
    };
  };

  home = {
    # pi already copies via OSC 52 over SSH, but a pi started inside a
    # multiplexer and reattached later over SSH has no SSH_* variables.
    sessionVariables = lib.mkIf pkgs.stdenv.hostPlatform.isLinux { PI_CLIPBOARD_OSC52 = "1"; };

    activation = {
      installPi = mkCurlInstaller {
        name = "pi";
        displayName = "Pi";
        installDir = "$HOME/.pi/agent/install";
        url = "https://pi.dev/install.sh";
        binPath = "$HOME/.local/bin/pi";
        installerCommand = [
          "${pkgs.nodejs_26}/bin/node"
          "${../config/pi/run-installer.cjs}"
          "${pkgs.bash}/bin/bash"
        ];
        # Prefer the managed entrypoint and expose the old npm install so the
        # upstream installer can migrate it after verifying the new release.
        extraPath = [
          "${pkgs.nodejs_26}/bin"
          "$HOME/.local/bin"
          "$HOME/.npm-global/bin"
          "/usr/bin"
          "/bin"
        ];
        postInstall = ''
          verboseEcho "pi: installed version: $("$BIN_PATH" --version 2>/dev/null || echo unknown)"
        '';
      };

      # First install only; the proxy's updater upgrades. Needs the linked
      # settings.json, which lists the package.
      installBillionContext = lib.mkIf config.dotfiles.pi.billionContext.enable (
        lib.hm.dag.entryAfter [ "installPi" "linkGeneration" ] ''
          _install_billion_context() {
            [[ ! -f "${billionContextEntry}" ]] || return 0
            run env PATH="${pkgs.nodejs_26}/bin:$HOME/.local/bin:/usr/bin:/bin" \
              "$HOME/.local/bin/pi" update --extension npm:billion-context \
              || echo "pi: WARN: failed to install billion-context" >&2
          }
          _install_billion_context
          unset -f _install_billion_context
        ''
      );

      # Wrapped in a function: activation entries are concatenated into one
      # `set -eu` script, so a bare `exit 0` here would silently skip every
      # later entry (launch agents, signer updates) with a success status.
      prunePiPackages = lib.hm.dag.entryAfter [ "installPi" ] ''
        _prune_pi_packages() {
          local npm_dir="$HOME/.pi/agent/npm"
          local pkg_json="$npm_dir/package.json"
          [[ -f "$pkg_json" ]] || return 0
          local extras
          extras=$(${pkgs.jq}/bin/jq -r --slurpfile allowed '${piAllowedPackagesFile}' \
            '(.dependencies // {}) | keys[] as $k | select($allowed[0] | index($k) | not) | $k' \
            "$pkg_json") || return 0
          [[ -n "$extras" ]] || return 0
          while IFS= read -r pkg; do
            [[ -n "$pkg" ]] || continue
            verboseEcho "pi: pruning undeclared package $pkg"
            run env PATH="${pkgs.nodejs_26}/bin:${pkgs.coreutils}/bin:/usr/bin:/bin" \
              ${pkgs.nodejs_26}/bin/npm uninstall --prefix "$npm_dir" "$pkg" >/dev/null 2>&1 \
              || echo "pi: WARN: failed to prune undeclared package $pkg" >&2
          done <<< "$extras"
        }
        _prune_pi_packages
        unset -f _prune_pi_packages
      '';
    };

    file = {
      # Generated configuration.
      ".pi/agent/settings.json" = {
        source = piSettingsFile;
        force = true;
      };
      ".pi/agent/mcp.json" = {
        source = piMcpFile;
        force = true;
      };
      ".pi/agent/pi-fff.json" = {
        source = piFffFile;
        force = true;
      };
      ".pi/agent/themes/${theme.name}.json" = {
        source = piThemeFile;
        force = true;
      };

      # Static configs — symlinked from config/pi/ so edits take effect without rebuild.
      # pi-web-access resolves its config dir as PI_CODING_AGENT_DIR ->
      # $XDG_CONFIG_HOME/pi -> ~/.pi/agent (homedir fallback). macOS leaves both
      # env vars unset, so it reads ~/.pi/agent/web-search.json — the pi agent
      # dir, not ~/.pi. Linux sessions export XDG_CONFIG_HOME=~/.config; the
      # matching xdg.configFile entry below covers that path. Both targets point
      # at the same source so `workflow: none` is honored on every host.
      ".pi/agent/web-search.json".source =
        config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/pi/web-search.json";

      # Extension configs — static JSON, symlinked.
      ".pi/agent/extensions/pi-permission-system/config.json".source =
        config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/pi/permission-system.json";
      # @tintinweb/pi-subagents reads global settings from ~/.pi/agent/subagents.json.
      ".pi/agent/subagents.json".source =
        config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/pi/subagents.json";

      # Shared global instructions and skills — harness-agnostic prose owned by
      # config/shared and symlinked into both harnesses as a context/memory file:
      # pi reads it as ~/.pi/agent/AGENTS.md, Claude reads it as CLAUDE.md. Both
      # are context files layered above project AGENTS.md, so the two harnesses
      # stay symmetric. Behavioral guidance only; safety lives in the permission
      # system, so `-nc` dropping this file is not a risk.
      ".pi/agent/AGENTS.md".source =
        config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/shared/AGENTS.md";
      ".pi/agent/skills".source = config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/shared/skills";

      # Per-file links combine shared prompts with the pi-only init command.
      ".pi/agent/prompts/adversarial.md".source =
        config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/shared/prompts/adversarial.md";
      ".pi/agent/prompts/lesson.md".source =
        config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/shared/prompts/lesson.md";
      ".pi/agent/prompts/init.md".source =
        config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/pi/prompts/init.md";
    }
    // piAgentFiles
    // lib.optionalAttrs config.dotfiles.pi.billionContext.enable {
      # Makes pi attach to the launchd proxy and never spawn its own. Files here
      # load before package extensions, and billion-context reads the variable
      # at load time.
      ".pi/agent/extensions/billion-context-attach.ts".text = ''
        export default function () {
          process.env.BILLION_CONTEXT_ATTACH ??= "http://127.0.0.1:${billionContextPort}";
        }
      '';
    }
    // lib.optionalAttrs workPlugins {
      # Claude Code plugin compatibility (modules/claude-plugins, README).
      ".pi/agent/extensions/claude-plugins.ts".source =
        config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/pi/extensions/claude-plugins.ts";
      # Every `pi` resource list is empty so pi does not auto-discover
      # directories here; only pi-subagents reads the declared agents.
      ".pi/agent/claude-plugins/package.json".source = jsonFormat.generate "claude-plugins-package.json" {
        name = "claude-plugins";
        private = true;
        pi = {
          extensions = [ ];
          skills = [ ];
          prompts = [ ];
          themes = [ ];
          subagents.agents = [ "./agents" ];
        };
      };
      ".pi/agent/claude-plugins/config.json".source = jsonFormat.generate "claude-plugins-config.json" {
        pluginsDir = "${config.dotfiles.claudePlugins.linksDir}/plugins";
        models = config.dotfiles.claudePlugins.modelAliases;
        # Claude Code tool names whose pi tools need the selectors above.
        tools = {
          Grep = "grep, ext:pi-fff/grep";
          Glob = "find, ext:pi-fff/find";
          WebFetch = webTools;
          WebSearch = webTools;
        };
        deniedTools = {
          WebFetch = "fetch_content";
          WebSearch = "web_search";
        };
      };
    };
  };

  # pi-web-access reads this path on Linux when XDG_CONFIG_HOME is set and
  # PI_CODING_AGENT_DIR is unset.
  xdg.configFile = {
    "pi/web-search.json".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/pi/web-search.json";

    # rpiv-todo uses XDG_CONFIG_HOME, falling back to ~/.config.
    "rpiv-todo/config.json".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/pi/rpiv-todo.json";

    # ponytail uses XDG_CONFIG_HOME, falling back to ~/.config.
    "ponytail/config.json".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/pi/ponytail.json";
  }
  // lib.optionalAttrs config.dotfiles.pi.billionContext.enable {
    "billion-context/billion-context.json".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/pi/billion-context.json";
  };
}
