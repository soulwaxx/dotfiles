{
  pkgs,
  config,
  lib,
  ...
}:

let
  cfg = config.dotfiles.claude.obsidian;
  homeDir = config.home.homeDirectory;
  defaultVaultPath = if pkgs.stdenv.hostPlatform.isDarwin then "${homeDir}/soulwaxx_brain" else null;
  # Embedding model for features.semantic; pulled on activation (macOS) when absent.
  embeddingModel = "embeddinggemma-2:270m";
  configDir = "${homeDir}/.config/obsidian-second-brain";
  workConfig = "${configDir}/work.json";
  # One config per vault, same features; sync.owner says who syncs the files
  # (the package never syncs). A null vaultPath is filled in at activation.
  mkProperties =
    name:
    { vaultPath, syncOwner }:
    pkgs.writeText name (
      builtins.toJSON {
        inherit vaultPath;
        sync.owner = syncOwner;
        # Keep the wiki_* tools reachable from pi's codemode (enabled in pi.nix)
        # without listing their declarations in its description (~1.2k tokens
        # per request), matching the MCP servers' exposure. Scripts find them
        # with searchTools()/describeTool().
        pi.toolExposure = "deferred";
        features = {
          guard = true;
          retrievalRefresh = true;
          autoRecall.enabled = false;
          # Local semantic search through the launchd Ollama service
          # (homebrew-packages.nix): wiki_search/CLI search use hybrid (BM25 +
          # embeddings) by default while the model identity verifies, else BM25
          # with a fallbackReason. embeddinggemma-2:270m won the package's gold
          # evaluation (soulwaxx/obsidian-second-brain#86 A13); "auto" applies
          # its documented query/document prefixes. refresh (package default:
          # off) rebuilds the cache incrementally in a detached low-priority
          # worker at session start and after wiki changes, so edited pages
          # keep their vectors.
          semantic = {
            enabled = true;
            model = embeddingModel;
            promptProfile = "auto";
            refresh = true;
          };
        };
      }
    );
  properties = mkProperties "obsidian-properties.json" {
    inherit (cfg) vaultPath;
    syncOwner = "obsidian-git";
  };
  # Google Drive for desktop syncs the work vault. Its path names the Drive
  # account, so it is resolved at activation instead of committed here.
  workProperties = mkProperties "obsidian-work-properties.json" {
    vaultPath = null;
    syncOwner = "external";
  };
  workDriveFolder = lib.escapeShellArg cfg.workVault.driveFolder;
  # Without a personal vault the work vault is also the default config, so
  # Claude and pi sessions started outside work-brain still use it.
  workIsDefault = cfg.vaultPath == null && cfg.workVault.enable;
  workTargets = [ workConfig ] ++ lib.optional workIsDefault "${configDir}/properties.json";
in
{
  imports = [
    (lib.mkAliasOptionModule
      [
        "claudeObsidian"
        "vaultPath"
      ]
      [
        "dotfiles"
        "claude"
        "obsidian"
        "vaultPath"
      ]
    )
  ];

  options.dotfiles.claude.obsidian = {
    vaultPath = lib.mkOption {
      type = lib.types.nullOr lib.types.str;
      default = defaultVaultPath;
      description = ''
        Absolute path to the Obsidian vault. Defaults to the shared vault on
        macOS hosts and null on Linux. Used to initialize the standalone
        package's editable properties file and to select the brain shell vault.
      '';
    };

    workVault = {
      enable = lib.mkEnableOption ''
        a second, Google Drive-synced work vault with its own config
        (~/.config/obsidian-second-brain/work.json, sync.owner external) and a
        work-brain shell that selects it through OBSIDIAN_AGENT_CONFIG. With
        vaultPath = null it also seeds the default properties.json'';
      driveFolder = lib.mkOption {
        type = lib.types.str;
        default = "My Drive/work_brain";
        description = ''
          Vault folder relative to the Drive for desktop account folder
          (~/Library/CloudStorage/GoogleDrive-<account>/). Exactly one account
          must contain it; mark it "Available offline" in Drive for desktop.
        '';
      };
    };
  };

  config = lib.mkMerge [
    (lib.mkIf (!workIsDefault) {
      # Create a user-editable property file only once; package upgrades and
      # switches must not overwrite local feature selections.
      home.activation.obsidianProperties = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        if [[ ! -e ${lib.escapeShellArg configDir}/properties.json ]]; then
          run mkdir -p ${lib.escapeShellArg configDir}
          run install -m 644 ${properties} ${lib.escapeShellArg configDir}/properties.json
        fi
      '';
      # The wiki skill's okf_mw middleware shells out to `python3`.
      # Provisioned by the single Python interpreter with PyYAML in shared.nix;
      # not declared here to avoid a home.packages conflict.
      #
      # This coexists with settings.json `disableSkillShellExecution: true`: that
      # flag only suppresses unaudited inline shell interpolation (!`...` and
      # ```! blocks) during skill/command preprocessing. The skills here invoke
      # their scripts as explicit `python3 ...` Bash-tool calls, which run
      # through the normal permission-audited tool path and are unaffected — so
      # provisioning the interpreter and keeping the gate are not in tension.
    })

    # Obsidian ships its own `obsidian-cli` inside the app bundle; the vault's
    # transport detection and any agent that shells out to `obsidian` expect it
    # on PATH. Link it into ~/.local/bin (already on PATH, non-Nix-managed like
    # the uv/claude symlinks that live there) instead of the hand-made symlink
    # in Homebrew's prefix, so it is reproducible. macOS only; the Obsidian cask
    # is declared in modules/homebrew-packages.nix. Best effort: warn, never
    # fail, if the app is absent.
    (lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
      # Reuse pi's managed npm package; its stable path follows package updates
      # without installing a second copy or pointing at a versioned Claude cache.
      home.file.".local/bin/obsidian-second-brain" = {
        source = pkgs.writeShellScript "obsidian-second-brain" ''
          exec ${pkgs.nodejs_26}/bin/node \
            "$HOME/.pi/agent/npm/node_modules/@soulwaxx/obsidian-second-brain/scripts/obsidian-second-brain.mjs" "$@"
        '';
        executable = true;
      };

      home.activation.obsidianCliLink = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        obsidianCli="/Applications/Obsidian.app/Contents/MacOS/obsidian-cli"
        if [[ -x "$obsidianCli" ]]; then
          run mkdir -p "$HOME/.local/bin"
          # The wiki skill's transport detection invokes "obsidian-cli";
          # link under that exact name (the bundle's own binary name). Keep the
          # legacy "obsidian" name too so anything calling that still resolves.
          run ln -sf "$obsidianCli" "$HOME/.local/bin/obsidian-cli"
          run ln -sf "$obsidianCli" "$HOME/.local/bin/obsidian"
          verboseEcho "obsidian-cli linked into ~/.local/bin (obsidian-cli + obsidian)"
        else
          echo "WARN: Obsidian.app not found at $obsidianCli; skipping obsidian-cli PATH link." >&2
        fi
      '';
    })

    # The package never downloads models; features.semantic needs this one
    # installed in the launchd Ollama (homebrew-packages.nix). Best effort:
    # warn, never fail.
    (lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
      home.activation.obsidianEmbeddingModel = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        ollama=/opt/homebrew/bin/ollama
        if [[ ! -x "$ollama" ]]; then
          echo "WARN: ollama not found at $ollama; skipping ${embeddingModel} pull." >&2
        elif ! "$ollama" list >/dev/null 2>&1; then
          echo "WARN: the Ollama service is not reachable; skipping ${embeddingModel} pull." >&2
        elif ! "$ollama" show ${embeddingModel} >/dev/null 2>&1; then
          run "$ollama" pull ${embeddingModel} || echo "WARN: ollama pull ${embeddingModel} failed." >&2
        fi
      '';
    })

    # pi-subagents replaces same-name agents rather than merging frontmatter.
    # Refresh the global override before package discovery. Home Manager owns
    # the link so removing this module also stops advertising the override.
    (lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
      home.file.".pi/agent/agents/wiki-vault.md".source =
        config.lib.file.mkOutOfStoreSymlink "${homeDir}/.pi/agent/wiki-vault.generated.md";
      home.file.".pi/agent/extensions/wiki-vault.ts".text = ''
        import { existsSync, readFileSync, renameSync, writeFileSync } from "node:fs";
        import { join } from "node:path";
        import { getAgentDir, parseFrontmatter } from "@earendil-works/pi-coding-agent";

        export default function () {
          const dir = getAgentDir();
          const source = join(dir, "npm/node_modules/@soulwaxx/obsidian-second-brain/agents/pi/wiki-vault.md");
          const target = join(dir, "wiki-vault.generated.md");
          let content = "---\nenabled: false\n---\n";
          try {
            const { frontmatter, body } = parseFrontmatter(readFileSync(source, "utf8"));
            // Without an ext: selector pi-subagents exposes every extension tool.
            if (!body || !String(frontmatter.tools).split(/[,\s]+/).includes("ext:obsidian-second-brain")) {
              throw new Error("missing prompt or wiki tool allowlist");
            }
            const agent = {
              ...frontmatter,
              name: "wiki-vault",
              model: ${builtins.toJSON config.dotfiles.pi.subagentModels.scout},
              thinking: "medium",
              disallowed_tools: "web_enable",
              exclude_extensions: "builtin:mcp, pi-background",
            };
            content = "---\n" + JSON.stringify(agent) + "\n---\n\n" + body + "\n";
          } catch (error) {
            console.warn("Disabling wiki-vault:", error);
          }
          if (existsSync(target) && readFileSync(target, "utf8") === content) return;
          const temp = target + "." + process.pid;
          writeFileSync(temp, content);
          renameSync(temp, target);
        }
      '';
    })

    (lib.mkIf (cfg.vaultPath != null) {
      # Optional vault shell; Claude and pi can use the configured wiki from
      # any cwd. Obsidian Git exclusively owns commits, pulls, and pushes.
      programs.zsh.initContent = ''
        brain() {
          (
            # The default config selects this vault; drop a work-brain selection.
            unset OBSIDIAN_AGENT_CONFIG
            cd ${lib.escapeShellArg cfg.vaultPath} || exit 1
            zsh -i
          )
        }
      '';

      home.activation.obsidianSecondBrainVaultCheck = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        if [[ ! -d ${lib.escapeShellArg cfg.vaultPath} ]]; then
          echo "WARN: brain vault path '${cfg.vaultPath}' does not exist on this host." >&2
        fi
      '';
    })

    # Work vault: one active vault per session, selected per shell by
    # OBSIDIAN_AGENT_CONFIG; Claude and pi started from work-brain use it.
    # The state marker is never seeded here: it comes from the reviewed
    # `setup --vault <V> --configure --sync-owner external` run, and until then
    # the package refuses writes with state-layout-missing.
    (lib.mkIf (pkgs.stdenv.hostPlatform.isDarwin && cfg.workVault.enable) {
      home.activation.obsidianWorkVault = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        obsidianWorkVault=""
        obsidianWorkVaultMatches=0
        for obsidianCandidate in "$HOME"/Library/CloudStorage/GoogleDrive-*/${workDriveFolder}; do
          if [[ -d "$obsidianCandidate" ]]; then
            obsidianWorkVault="$obsidianCandidate"
            obsidianWorkVaultMatches=$((obsidianWorkVaultMatches + 1))
          fi
        done
        if [[ "$obsidianWorkVaultMatches" -ne 1 ]]; then
          echo "WARN: expected one Drive for desktop folder ~/Library/CloudStorage/GoogleDrive-*/${cfg.workVault.driveFolder}, found $obsidianWorkVaultMatches; skipping the work vault config." >&2
        else
          # Seed each missing config once; never overwrite local edits.
          for obsidianWorkTarget in ${lib.escapeShellArgs workTargets}; do
            if [[ ! -e "$obsidianWorkTarget" ]]; then
              obsidianWorkTmp="$(${pkgs.coreutils}/bin/mktemp)"
              ${pkgs.jq}/bin/jq --arg vault "$obsidianWorkVault" '.vaultPath = $vault' ${workProperties} >"$obsidianWorkTmp"
              run mkdir -p ${lib.escapeShellArg configDir}
              run install -m 644 "$obsidianWorkTmp" "$obsidianWorkTarget"
              rm -f "$obsidianWorkTmp"
            fi
          done
          # Same rule as the package's state_layout.py: sha256(realpath)[:16].
          obsidianWorkId="$(printf '%s' "$(${pkgs.coreutils}/bin/realpath "$obsidianWorkVault")" | ${pkgs.coreutils}/bin/sha256sum | ${pkgs.coreutils}/bin/cut -c1-16)"
          obsidianStateHome="''${XDG_STATE_HOME:-}"
          [[ "$obsidianStateHome" == /* ]] || obsidianStateHome="$HOME/.local/state"
          if [[ ! -e "$obsidianStateHome/obsidian-second-brain/vaults/$obsidianWorkId/vault.json" ]]; then
            echo "WARN: work vault has no state marker; preview and apply: OBSIDIAN_AGENT_CONFIG=${workConfig} obsidian-second-brain setup --vault \"$obsidianWorkVault\" --configure --sync-owner external" >&2
          fi
        fi
      '';

      programs.zsh.initContent = ''
        work-brain() {
          (
            export OBSIDIAN_AGENT_CONFIG=${lib.escapeShellArg workConfig}
            vault="$(${pkgs.jq}/bin/jq -er '.vaultPath // empty' "$OBSIDIAN_AGENT_CONFIG")" || {
              echo "work-brain: no vaultPath in $OBSIDIAN_AGENT_CONFIG" >&2
              exit 1
            }
            cd "$vault" || exit 1
            zsh -i
          )
        }
      '';
    })
  ];
}
