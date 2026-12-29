# dotfiles

Declarative cross-platform dotfiles using **Nix flakes**, **nix-darwin**, **Home Manager**, and macOS **Homebrew**. One repo manages macOS workstations and Linux hosts.

## Quick start

Bootstrap a fresh machine (installs Nix, installs Homebrew on macOS, clones repo, builds config):

```bash
curl -fsSL https://raw.githubusercontent.com/soulwaxx/dotfiles/main/bootstrap.sh | bash -s -- <host-name>
```

Available hosts: `work-macbook`, `personal-mac`, `oci-arm`, `probook`, `tnas-f2-424`

After cloning, `nix run .#hosts` prints the host inventory from `flake.nix`.

Some host data lives in untracked files. Create them as listed in [Local machine files](#local-machine-files-untracked); create `~/.gitconfig.personal` before switching any host. On work hosts, also create `~/.gitconfig.local` before the first switch or switch again afterwards.

Set `DOTFILES_DIR` when bootstrapping or switching from a nonstandard clone path. Relative `dotfilesDir` values in `flake.nix` are resolved under `$HOME`; absolute values are supported for hosts that need a fixed custom path.

## Usage

### Apply changes (macOS)

```bash
nix run .#switch-work
nix run .#switch-personal
# Host-name aliases also work:
nix run .#work-macbook
nix run .#personal-mac
```

### Apply changes (Linux)

```bash
nix run .#switch-oci-arm
nix run .#switch-probook
nix run .#switch-tnas
# Host-name aliases also work:
nix run .#oci-arm
nix run .#probook
nix run .#tnas-f2-424
```

### Validate without building

```bash
nix run .#check
```

### Build activation outputs for this system

```bash
nix run .#check-build
```

### Format Nix files

```bash
nix run .#fmt
```

### Verify formatting

```bash
nix run .#fmt-check
```

### Development shell

```bash
nix develop
```

### Rollback

```bash
# Home Manager
home-manager generations
home-manager switch --generation <N>

# nix-darwin
darwin-rebuild switch --rollback
```

## Structure

The repo is organized around a small set of ownership boundaries:

- `flake.nix` declares every host and generates switch/check apps.
- `hosts/` selects platform and role profiles for each machine.
- `modules/profiles/` defines shared, platform, and role layering.
- `modules/` owns generated Home Manager, nix-darwin, Homebrew, shell, editor, AI-tool, and package configuration.
- `config/` contains hand-edited files that are symlinked into place where live editing is useful.

Start with `flake.nix`, then read `modules/profiles/base-home.nix` plus the relevant platform and role profile. Most tool-specific behavior lives in one module named after the tool.

## How it works

- **macOS**: nix-darwin manages system-level settings (Homebrew packages/casks, Touch ID sudo, defaults). Home Manager manages user dotfiles and generated config.
- **Linux**: Home Manager standalone manages shell/config wiring and native Nix packages. Linuxbrew is not managed by this repo.
- **Host inventory**: `flake.nix` declares host name, username, module, system, switch app, and role (`work` or `personal`) in one attrset per platform. The role selects which untracked files `local-files.sh` checks. Configuration outputs and `nix run .#switch-*` apps are generated from that inventory.
- **Package ownership**: Homebrew owns most fast-moving user tools on macOS only. Linux CLI tools live in `modules/linux/packages.nix`. Nix also owns Home Manager modules, generated config, shell integration, Python libraries used by shell tools, bootstrap tools that must be in the Nix profile, and the pinned macOS Terraform binary. macOS switches uninstall undeclared Homebrew packages but do not upgrade declared packages; run `brew-upgrade` or `cfg-upgrade` explicitly when upgrades are intended.
- **Terraform/OpenTofu**: Apple Silicon macOS hosts use Nix-managed Terraform pinned in `modules/terraform.nix`. Linux hosts use Nix-managed `opentofu`.
- **Kubernetes tooling**: `dotfiles.kubernetes.enable` controls shared Kubernetes CLIs and K9s integration. Work hosts turn it on through `modules/profiles/work-home.nix`; Linux hosts set it explicitly in the `flake.nix` inventory.
- **Shell completion**: native zsh completions feed `fzf-tab`, `fzf` stays in place for shell widgets and fuzzy pickers, and Atuin owns history search.
- **Config files** in `config/` are symlinked into `$HOME` via `mkOutOfStoreSymlink` only where this repo intentionally owns the live file. Claude settings are reconciled from `config/claude/settings.json` by Nix; runtime `pluginConfigs` preferences (such as vault agent effort selected in `/config`) survive activation unless the repo explicitly overrides them, while other live settings reset to the repo version; Claude instructions, statusline, rules, shared hooks, and shared skills are symlinked; package hooks are installed by their owning plugins. VS Code settings are symlinked by `modules/vscode.nix`. pi reads the shared global instructions via `~/.pi/agent/AGENTS.md` (a context/memory file, symmetric with Claude's `CLAUDE.md`) and the shared skills tree via `~/.pi/agent/skills`.
- **AI MCP servers** live in `modules/mcp-servers.nix`. Claude and pi each render their own schema from the same source; common servers are shared, and work-only servers are gated by the work profile. The standalone [obsidian-second-brain](https://www.npmjs.com/package/@soulwaxx/obsidian-second-brain) integration is enabled only on macOS: pi loads `npm:@soulwaxx/obsidian-second-brain`, while Claude Code installs the same npm artifact as `obsidian-second-brain@obsidian-second-brain` at user scope through the `soulwaxx/obsidian-second-brain` GitHub marketplace. Both use `~/.config/obsidian-second-brain/properties.json` for the vault and feature selection; activation seeds this editable file only when absent. Guard, generated navigation, and retrieval refresh default on; deprecated agent auto-commit defaults off. The seed sets `pi.toolExposure` to `deferred`, so pi neither declares the read-only `wiki_*` tools nor lists them in the codemode description; codemode scripts find them with `searchTools()`/`describeTool()`, and pi falls back to direct tools when codemode is inactive (for example in subagents). Prompt-time BM25 recall is on (`autoRecall`, hybrid recall off because the vault's vector cache exceeds the recall deadline's size limit). Semantic search is on (`features.semantic`: `embeddinggemma-2:270m`, the package's gold-evaluated model, with its `auto` prompt profile): wiki search is hybrid by default through the launchd Ollama service, and `refresh` keeps the vector cache current in a detached low-priority worker. Activation pulls the model when it is missing and only warns when Ollama is unavailable. Because the seed applies only when the file is absent, change an existing file by hand (or delete it and switch). Obsidian Git exclusively owns commits, pulls, and pushes and must be installed/enabled by the owner; use the package's preview/hash-confirmed [configuration workflow](https://github.com/soulwaxx/obsidian-second-brain/blob/main/docs/setup.md) to configure it and exclude derived state from Git. Linux switches disable an existing user-scoped Claude plugin; pi omits the package. From any working directory, invoke `/obsidian-second-brain:wiki` in Claude Code or `/skill:wiki` in pi. The focused `wiki-query`, `wiki-save`, `wiki-ingest`, `wiki-research`, and `wiki-health` skills use the same prefixes. The optional vault shell (`brain`) only enters the vault; it does not sync it. Home Manager exposes `obsidian-second-brain` in `~/.local/bin`, reusing pi's installed npm package for CLI search/doctor/build commands without a second installation. Pi exposes the packaged vault specialist as the `wiki-vault` agent type (see [Subagents](#subagents)); Claude's specialist inherits its Claude session settings. Package updates are explicit: `pi update npm:@soulwaxx/obsidian-second-brain`; for Claude Code, run `claude plugin marketplace update obsidian-second-brain` followed by `claude plugin update obsidian-second-brain@obsidian-second-brain --scope user`.
- **AI harness security**: `@gotgenes/pi-permission-system` owns declarative authorization in pi through `config/pi/permission-system.json`; Claude Code uses `config/claude/settings.json`. Permissions protect secret content and catastrophic machine operations, and ask before external or destructive effects.
- **Shared prompts**: `config/shared/prompts/` owns `/adversarial` and `/lesson`, linked individually into `~/.claude/commands/` and `~/.pi/agent/prompts/`. Use `$ARGUMENTS` and prose defaults for compatibility with both harnesses. Pi keeps its own `/init` in `config/pi/prompts/init.md`; Claude uses its built-in `/init`. Switch once to install the links, then use `/reload` in active pi sessions after prompt edits.
- **Repository skills**: `~/.claude/skills` is a symlink to `config/shared/skills`; pi reads the same tree via `~/.pi/agent/skills`. Shared skills are explicit-only (`disable-model-invocation: true`); generated agents read the skills they need by path. The Obsidian `wiki` skill is owned by [obsidian-second-brain](https://github.com/soulwaxx/obsidian-second-brain).
- **Vendored skills**: several skills are adapted from [mattpocock/skills](https://github.com/mattpocock/skills) (MIT). They are an adapted fork rather than a verbatim mirror. Harness-neutral tool wording, local workflow changes, and cross-skill references were added locally, so re-vendoring blindly regresses that work. Adapted skills and their upstream paths: `code-review`, `implement`, `research` (under `skills/engineering/`); `grilling`, `handoff` (under `skills/productivity/`); and `writing-great-skills` (upstream `skills/productivity/writing-for-agents`, renamed). To check for updates: `git clone --depth 1 https://github.com/mattpocock/skills` and diff each `skills/<bucket>/<name>/` against `config/shared/skills/<name>/`. Ignore the upstream em-dash→colon prose sweep and harness-specific tool names already handled locally. Port substantive workflow changes by hand.
- **Shared host shape** lives in `modules/profiles/base-home.nix` plus platform (`darwin-home.nix`, `linux-home.nix`) and role (`work-home.nix`, `personal-home.nix`) profiles; host files import these profiles explicitly.
- **Host-specific logic** lives in `hosts/<name>.nix` and `modules/host-specific/` — no hostname checks in shell files.

## Maintenance rules

- Prefer declarative ownership over exact reproducibility: the repository declares which tools are installed and how they are configured, and tools stay unpinned by default. Justify each pin or other exception next to it. `flake.lock` and the pinned Terraform binary still apply.
- Add a host by editing the `darwinHosts` or `linuxHosts` inventory in `flake.nix`, then add only the role/platform delta under `hosts/` or `modules/host-specific/`.
- Add macOS Homebrew formulae/casks to `modules/homebrew-packages.nix`.
- Add Linux CLI packages to `modules/linux/packages.nix`; Linuxbrew is intentionally not used.
- Add Kubernetes tools on macOS via Homebrew (`modules/homebrew-packages.nix` `kubernetesBrews`, folded into `workBrews`) and on Linux via Nix (`modules/linux/packages.nix` `kubernetesPackages`, gated by `dotfiles.kubernetes.enable`), or a dedicated module such as `modules/k9s.nix`. Both paths follow `dotfiles.kubernetes.enable`, which is false on `personal-mac`.
- Add a package to another Nix module when Home Manager needs it for generated config, shell activation, runtime integration, or platform-specific ownership.
- Run `nix run .#check` before switching hosts; it runs the dotfiles behavior checks (`bootstrap`, `claude-plugins`, `claude-state-jq`, `herdr`, `pi-claude-plugins`, `pi-config`, `pi-installer`, and `pi-roam`), then evaluates each host's activation/system derivation path so a broken `home.file` source or package attr fails fast without a cross-build. Tests and flake checks are executable verification, not model directives.
- Run `nix run .#check-build` when changing activation scripts, generated files, MCP wiring, or Home Manager/nix-darwin module structure. It builds every declared host output for the current system; other-system hosts are evaluation-checked only. `nix run .#check-full` runs `check` and then `check-build`.
- Add shared MCP servers in `modules/mcp-servers.nix`; add tool-specific differences inside that server entry instead of duplicating definitions in `modules/claude/mcp.nix`.
- Treat `~/.pi/agent/settings.json` and `~/.pi/agent/mcp.json` as read-only. Home Manager owns both files. Change Pi settings, packages, extensions, and MCP servers in this repository, then switch the host.
- Add shared skills under `config/shared/skills/<name>/SKILL.md`. Home Manager links `config/shared/skills` to `~/.claude/skills`; pi reads the same tree via `~/.pi/agent/skills`. Mark repository skills explicit-only (`disable-model-invocation: true`) so they are invoked by name.
- Some shared skills are vendored (and re-authored) from upstream projects. When a skill is derived from an external source, record its provenance and update-check steps in a `VENDOR.md` beside its `SKILL.md`, so a future agent can diff against upstream and port improvements without re-discovering the source.

Useful shell aliases:

| Alias                   | What it does                                                                    |
| ----------------------- | ------------------------------------------------------------------------------- |
| `cfg-check`             | Validate the flake across Darwin and Linux outputs                              |
| `nix run .#check-build` | Build every declared host output for this system                                |
| `nix run .#fmt-check`   | Verify Nix formatting without modifying files                                   |
| `nix run .#hosts`       | Print the declared host inventory from `flake.nix`                              |
| `nix-switch-refresh`    | Reapply this host's declared config with a forced Nix fetch refresh             |
| `nix-switch`            | Reapply this host's declared config                                             |
| `cfg-realign`           | Check, then switch back to declared config                                      |
| `cfg-upgrade`           | Update flake inputs, check, run tool upgrades, then switch                      |
| `brew-upgrade`          | macOS only: update and upgrade Homebrew packages                                |
| `linux-realign`         | Linux only: check/switch, then clean Nix store                                  |
| `linux-upgrade`         | Linux only: update flake inputs, switch, then clean Nix store                   |

## Yazi trial

Use `y` in zsh to browse and return to the final directory: native `q` writes the directory for the shell wrapper, while `Q` quits without changing it. In Neovim, `<leader>fy` opens Yazi at the current file, falling back to cwd for unnamed or special buffers. Snacks explorer and FFF find/grep remain unchanged; directory opening is not redirected to Yazi. Existing `p7zip` supplies `7z` for archive support on both platforms.

Check previews separately: run standalone `y` in a terminal and inspect representative text, image, and archive files; then use `<leader>fy` inside Neovim and check the same previews there. Image preview depends on the terminal and embedded terminal capabilities, so success in one does not establish success in the other.

Focused regression tests (from the repository, requiring Neovim and zsh but no Yazi or plugins):

```bash
nvim --headless -u NONE -i NONE -c 'luafile tests/nvim-yazi.lua'
bash tests/yazi-shell.sh
```

## Herd updates

Herd itself follows the standard `cfg-upgrade` workflow: Homebrew updates it on macOS, and the updated nixpkgs input supplies it on Linux. These are the latest versions available from each package manager, which can lag upstream releases. A plain `nix-switch` does not update Homebrew or `flake.lock`; do not use `herdr update` for these package-manager-owned installs.

No Herd plugins are declared. On every switch, `modules/herdr.nix` only installs Herd's pi and Claude integrations; the `herdr` flake check tests this with a mocked `herdr`. Plugins installed earlier stay on disk until removed manually.

Package updates leave compatible running Herd servers in place. Reopen Herd to use the updated client; restart a session only when you are ready to pick up server-side changes.

## Rex

Both Macs install the stable `rex-app` cask alongside Ghostty + Herdr. Linux hosts install the pinned upstream Rex CLI and personal server, not a GUI or an always-on service. No network listener, SSH host, Tailscale, device pairing, or agent hook is configured by these dotfiles.

All five hosts share `config/rex/init.lua`. Edit it for shortcuts or resume rules, then run `rex config check` and `rex config reload` on the machine running the Rex server. Rex preserves the layout on server restart but opens fresh shells instead of automatically restarting agents. On macOS, `⌘T`, `⌘N`, and `⌘⇧R` open a tab, open a window, and reload Lua; native pane/session bindings and `⌘W` are unchanged.

**Fully quit Rex with Cmd+Q before running `nix-switch` from another terminal on a Mac.** Quitting the app normally leaves its server and sessions running. If Rex is still running when Home Manager reaches the client preference step, it warns and skips the writes. After quitting, run `rex-apply-preferences` from another terminal, then reopen Rex. No second switch is needed.

`modules/rex.nix` manages the theme, terminal, and activity preferences. The Dock icon, other custom themes, connection settings, and session state stay local. A Lua reload does not reapply macOS preferences.

**Catppuccin Mocha (Dotfiles)** matches Ghostty's configured palette, including the darker background that a stock theme import misses. Rex uses Display P3 without contrast or palette remapping, and uses JetBrainsMono Nerd Font Mono Medium to approximate Ghostty's thickened Regular face.

Homebrew owns macOS app updates: use `brew-upgrade` or `cfg-upgrade`, which explicitly include the cask. On Linux, update the pinned Rex input with `nix flake update rex` before switching. Rex 1.0 does not expose client preferences in Lua, so the Mac activation uses selected UserDefaults keys. Recheck those keys and the custom theme payload format when updating beyond Rex 1.0.

## Pi maintenance

Pi uses the upstream managed installer from `https://pi.dev/install.sh`, which pins core dependencies under `~/.pi/agent/install` and exposes `pi` through `~/.local/bin/pi`. Activation installs only when that executable is missing. On the first switch after migration, the installer verifies the managed release before removing the old npm copy from `~/.npm-global`; configuration, credentials, sessions, and extensions under `~/.pi/agent` remain in place. Later switches and flake updates do not upgrade an existing Pi installation. Extension sources in `modules/pi.nix` remain unversioned.

Update the core and extensions explicitly:

```bash
pi update
pi --version
pi update --extensions
# Or update one declared extension:
pi update npm:@gotgenes/pi-permission-system
pi list
npm list --prefix "$HOME/.pi/agent/npm" --depth=0
```

Use `pi update` for the managed core and `pi update --extensions` for extensions. Package updates reconcile installed resources without changing their declarations. Add or remove declarations in `modules/pi.nix`, not through `pi install`, `pi remove`, or `pi config`, which write Home Manager-owned settings. Run the repository checks before switching changed generated settings or MCP wiring. Restart Pi after package updates or changes to `config/pi/subagents.json`; static permission configuration is symlinked from `config/pi/permission-system.json`.

The restore policy asks before worktree-discarding restores. Its narrow staging-only exceptions require an explicit `--` immediately after `--staged` or `-S`, so subsequent pathspecs cannot enable worktree restoration:

```bash
git restore --staged -- <pathspec>
git restore -S -- <pathspec>
```

Other option layouts, including staging-only commands with Git global options, conservatively require confirmation. Permission prompts emit a terminal bell; whether it produces a sound or visual indication depends on the terminal settings.

### Pi Roam

[Pi Roam](https://github.com/earendil-works/pi/tree/main/apps/roam) is an experimental browser-based Pi server. `modules/pi-roam` installs it on `personal-mac` only, next to the pi CLI. The first switch installs the latest stable version; nothing starts or upgrades it automatically.

```bash
pi-roam            # start in the background and print a sign-in link
pi-roam status     # also: restart, stop
pi-roam update     # install the latest stable version, then run: pi-roam restart
pi-roam rollback   # return to the previous version (data migrations are not undone)
```

On the first start, open the link and sign in to the declared Anthropic provider in Global Settings. Sign-ins are separate from pi's. `pi-roam config check` reports whether the generated configuration applies.

- **Shared with pi:** `AGENTS.md`, skills, prompts, web search, default model, and the subagent definitions in `modules/lib/subagents.nix`. Skills and prompts are linked one by one, so a new one needs a switch to appear in Pi Roam.
- **Subagents:** Pi Roam has no named agent profiles. A generated `subagents` skill tells the main agent which model and tools to pass. All of them get `bash`, their only way to search files; only `worker` gets `write` and `edit`.
- **Wiki:** the `@soulwaxx/obsidian-second-brain` package that pi installs is also loaded as a Pi Roam plugin, with the same `properties.json` and vault. After `pi update` upgrades it, run `pi-roam apply`. `pi-roam plugin list` shows whether it is loaded. The launcher does not pass `OBSIDIAN_AGENT_CONFIG`, so Pi Roam always uses the default vault, also from `work-brain`.
- **GitHub:** agents use `gh`. Pi Roam cannot authenticate to GitHub's MCP server.

Accepted security gaps, to revisit before enabling any remote access (Radius, LAN, or a proxy):

- Nothing replaces `config/pi/permission-system.json`. The main agent and every subagent run any command as your user without confirmation, and can read `~/.secrets` and other credentials.
- The wiki plugin checks only the `write` and `edit` tools. Shell commands can change wiki pages unchecked, and a plugin that is off or fails to load checks nothing.
- Read-only subagents are read-only by instruction: `bash` can still change files. Their tool lists also apply only when the main agent passes them.
- The launcher passes an allowlist of environment variables, so values exported from `~/.secrets` do not reach agents that way. This is not isolation.
- Pi Roam listens on localhost only, and repository `.pi/mcp.json` files are off.

### Ponytail

[Ponytail](https://github.com/DietrichGebert/ponytail) adds a "write less code" instruction to Pi's system prompt. It is configured for Pi only, not Claude Code. `modules/pi.nix` declares `npm:@dietrichgebert/ponytail`, unpinned, on every host with its skills filtered out. Of the generated and plugin subagents, only `worker` keeps it; `wiki-vault` and the others exclude it.

- **Install:** switch, then start Pi; it installs missing declared packages at startup.
- **Settings:** `config/pi/ponytail.json`, linked to `~/.config/ponytail/config.json` (`lite` mode, quiet startup, status visible). The link points into this checkout, so editing the file or running `/ponytail default <mode>` changes a tracked file. `PONYTAIL_DEFAULT_MODE` overrides it.
- **Update:** `pi update --extension npm:@dietrichgebert/ponytail` (or `pi update --extensions`), then restart Pi.
- **Troubleshooting:** check `pi list` and `/ponytail status`. A session keeps its own mode, and a message that is only `stop ponytail` or `normal mode` turns it off. The `/ponytail-*` skill commands do not work because the skills are filtered out.
- **Rollback:** `/ponytail off` for one session, or set `defaultMode` to `off` for new ones.

### Billion Context

[Billion Context](https://github.com/ranxianglei/billion-context) is a local proxy that compresses long Pi conversations. It is enabled on `personal-mac` only (`dotfiles.pi.billionContext.enable`). It sees all routed model traffic, including provider credentials, and upgrades itself to unreviewed new releases.

**Install.** `nix run .#personal-mac` installs `npm:billion-context` with `pi update` if it is missing, starts the launchd agent `org.nix-community.home.billion-context` on `127.0.0.1:8787`, and adds a Pi extension that attaches to it. A failed install only warns. Restart Pi afterwards.

**Settings.** `config/pi/billion-context.json` is linked to `~/.config/billion-context/billion-context.json`. It uses the external proxy (`pi.inline: false`), disables its subagent tools, keeps `/acp` and `/acp-cache`, and enables content retrieval (CCR), persistence, and cache keepalive. Edits in the checkout apply through the link; restart the proxy and Pi. Saving settings in the proxy's web UI can instead replace the link with a regular file, which the next switch renames to `*.hm-backup`.

Before using it, note:

- **Permissions and wiki guard:** `decompress` with `toFile` writes from the proxy process. Pi's path rules and the wiki write guard do not check that path, so it can overwrite files or wiki pages, including from agents meant to be read-only.
- **Usage:** keepalive replays the last request of an idle Anthropic-wire session to keep the provider cache warm, for up to 2 hours. These requests count against your usage.
- **Retention:** conversations and retrieved content are stored in cleartext under `~/.local/share/billion-context/`, with no expiry (archiving and cleanup are off). Logs are in `~/.local/state/billion-context/` and `~/Library/Logs/billion-context.log`; launchd does not rotate the latter. The proxy has no authentication, so other local processes can reach it. List or delete sessions with `node ~/.pi/agent/npm/node_modules/billion-context/dist/index.js sessions ls` (or `sessions rm <id>`).

**Updates.** The running proxy checks npm and, after a staggered delay (15 minutes to 48 hours by default), upgrades its Pi-managed copy through `pi update`. `pi update --extension npm:billion-context` upgrades immediately. A critical advisory only logs a warning for Pi-managed copies; it does not force a version change or downgrade. `bili pin` does not hold this automatic `pi update` path. Nothing restarts automatically: when no request is running, restart the proxy, then Pi.

```bash
launchctl kickstart -k gui/$(id -u)/org.nix-community.home.billion-context
```

**Troubleshooting and recovery.**

```bash
launchctl print gui/$(id -u)/org.nix-community.home.billion-context
tail -n 50 ~/Library/Logs/billion-context.log
lsof -nP -iTCP:8787 -sTCP:LISTEN   # another process on the port?
```

If the package is missing, run `pi update --extension npm:billion-context`; launchd retries every 30 seconds. If the proxy is down, Pi does not start a second one: requests go directly to the provider **uncompressed**. A long session can then exceed the model's context window or be refused locally. Restart the agent with the command above; Pi retries the connection on later requests, or restart Pi. `BILLION_CONTEXT_PLUGIN=0 pi` starts Pi without routing through the proxy; use a new session for this.

**Rollback.** For a temporary bypass, use `BILLION_CONTEXT_PLUGIN=0 pi` in a fresh session. To remove the integration, revert the host opt-in and its corresponding host test expectation together, run both checks, switch, and restart Pi. Stored data stays until you delete it. Don't append a version to either Pi npm declaration: the activation allowlist matches unversioned package names and would prune the installed copy.

`darwin-rebuild switch --rollback` does not restore the Pi-installed package version, checkout-linked settings, or stored data. A session compressed by the proxy may not fit when resumed without it.

### Smoke tests

These confirm installation and wiring only. They do not test or accept the permission rules.

```bash
nix run .#check
pi list
curl -fsS http://127.0.0.1:8787/__bili/health   # personal-mac
curl -fsS http://127.0.0.1:8787/__bili/status   # running and installed versions
```

In a new Pi session, check `/ponytail status` and the footer for `lite`. Toggle `/ponytail off` and `/ponytail lite`. On `personal-mac`, use a non-sensitive test project:

1. Send a prompt and check `/acp` and `/acp-cache`. Confirm only one proxy listens on port 8787.
2. Start a scout and a worker. Check that the proxy tracks their sessions, only the worker gets Ponytail, and no duplicate delegation tools appear.
3. In a long test session, confirm `/acp` reports compression and recover an earlier detail by retrieval. After an update, restart the idle proxy and Pi and compare running and installed versions again.

### Claude Code plugins

Work hosts load team Claude Code plugins in both harnesses from one local marketplace checkout. The untracked `~/.config/claude-plugins.json` names the checkout and plugins, so employer identifiers stay out of this repository (see [Local machine files](#local-machine-files-untracked)). Each switch runs `modules/claude-plugins/activate.sh`, which:

- clones the checkout from `repo` when `path` is missing;
- registers it as a Claude Code `directory` marketplace, installs and enables the listed plugins at user scope, and disables other plugins of that marketplace. Claude Code documents that it loads relative-path plugins of a local marketplace in place, and `claude plugin list --json` reports `readFromFolder` as the checkout, so `git pull` should apply at the next session or `/reload-plugins` (it also keeps a copy under `~/.claude/plugins/cache/`; confirm with a skill change after pulling);
- links the plugin roots and their skills under `~/.local/share/claude-plugins/{plugins,skills}`. Agent prompts use these links; for example, `infra-reviewer` reads `skills/kubernetes-skill` there.

Removing the file removes the links on the next switch; disable the plugins with `claude plugin disable`. A marketplace with the same name from another source is reported, not replaced.

In pi, `config/pi/extensions/claude-plugins.ts` reads the linked plugins. Skills and agents whose names `config/shared/skills` or `~/.pi/agent/agents` already define keep the dotfiles version; the rest merge in:

- Plugin skills load in place but are hidden from the model's skill list, as with `disable-model-invocation: true`, so run them with `/skill:<name>`. Claude Code offers no equivalent: `skillOverrides` does not apply to plugin skills.
- Plugin agents are translated into `~/.pi/agent/claude-plugins/agents/`, a local pi package that pi-subagents ranks below every personal and project agent. `/agents` lists them read-only; use Eject to customize one. The extension rewrites and prunes that directory at startup, so edit the plugin source instead. The translation maps `model` aliases to `dotfiles.claudePlugins.modelAliases`, `effort` to `thinking`, `background`, `maxTurns`, Claude Code tool names (`Grep`, `Glob`, `WebFetch`, `WebSearch`, and MCP names including `claude_ai_<Name>` connectors) to their pi forms, preloads `skills:` by path, and reports unsupported fields at startup.
- `${CLAUDE_SKILL_DIR}`, `${CLAUDE_PLUGIN_ROOT}`, and `$ARGUMENTS` are resolved when the model reads plugin files or runs `/skill:<name> <args>`.

Plugin `commands/`, hooks, MCP servers, and `.lsp.json` are not loaded in pi.

### Subagents

Pi uses [`@tintinweb/pi-subagents`](https://github.com/tintinweb/pi-subagents), which ships only an extension. It provides the `Agent`, `get_subagent_result`, `steer_subagent`, and (when enabled) `SubagentWorkflow` tools and the `/agents` menu. Children run in-process as separate pi sessions.

- Agents: the repository declares `scout`, `researcher`, `reviewer`, `infra-reviewer`, and `worker`, generated from `config/shared/agents/` into `~/.pi/agent/agents/`. Models come from `dotfiles.pi.subagentModels`.
- Context: generated agents use `prompt_mode: replace` and `skills: false`, so a child starts with only its agent prompt, not the parent's system prompt, skills, or conversation. Each prompt first tells the agent to read `~/.pi/agent/AGENTS.md` and the `AGENTS.md` files for its working directory; the reviewer, researcher, and infra-reviewer then read their skills by path. Each assignment needs a self-contained brief.
- Tools: `tools:` narrows built-in tools only; any `ext:` entry turns extension tools into an allowlist. Read-only agents get `read`, `bash`, `ls`, and pi-fff's `grep` and `find`; `researcher` and `infra-reviewer` add `web_enable`, `web_search`, `fetch_content`, and `get_search_content` (web tools are deferred, so children activate them through `web_enable`); `worker` adds those plus `edit` and `write`. Agents without web tools, including `wiki-vault`, set `disallowed_tools: web_enable`: pi-web-access re-adds its loader after the `ext:` allowlist is applied, so it would otherwise appear (uncallable) on turn 1. Codemode/MCP and wiki tools stay out of the repository agents. `exclude_extensions: builtin:mcp` keeps these agents and `wiki-vault` from starting MCP servers they could not use. Other extensions still load, including the permission system.
- Permissions: children have no UI and the package does not announce them to the permission system, so `allow` and `deny` rules apply but `ask` rules block the call, in foreground and background alike. Revisit if the package starts emitting `subagents:child:session-created` (which enables ask forwarding to the parent session). Read-only agents keep `bash` for investigation; their instructions do not sandbox shell mutations, so the permission policy remains the authorization boundary.
- `config/pi/subagents.json` is symlinked to `~/.pi/agent/subagents.json`, the package's global settings:
  - `disableDefaultAgents` hides the bundled `general-purpose`, `Explore`, and `Plan`. `fallbackSubagent: "none"` makes an unknown `subagent_type` fail; otherwise it would fall back to an all-tools `general-purpose`.
  - `packageAgents: true` loads agents shipped by pi packages. Only obsidian-second-brain ships one (macOS only): `wiki-vault`, the vault specialist, supported under this runner since 3.8.1 ([soulwaxx/obsidian-second-brain#76](https://github.com/soulwaxx/obsidian-second-brain/pull/76)). Unlike the repository agents, it inherits package skills and gets `read`, `bash`, `grep`, `find`, `edit`, `write`, and the package's `wiki_*` tools. `modules/obsidian-second-brain.nix` shadows it with a global copy that pins the scout model at medium thinking (the package sets no model, so it would inherit the parent's), denies `web_enable`, and excludes `builtin:mcp`; resync that copy's frontmatter and `config/pi/agents/wiki-vault.md` body after package updates. `packageWorkflows: false` keeps workflow scripts limited to your own.
  - `maxSubagentDepth: 1` prevents nested delegation, `schedulingEnabled: false` disables scheduled runs, and `workflowsEnabled: false` drops `SubagentWorkflow`: its ~22k-character description was sent with every request, yet it runs only when explicitly requested and never had. Re-enable it here (next session) to use scripted `agent()`, `parallel()`, and `pipeline()` orchestration. `strictAgentFiles` fails startup on a broken agent file, `reportUsage` adds subagent spend to the session's footer and `/cost` totals, `showCost` prints estimated cost beside subagent token counts, and `showModel` adds the model and thinking level.
  - `worktreeIsolation: false` removes the `isolation` option, so every child works in the session's checkout. Do not run two writing agents on the same files at once.
  - Other settings use package defaults: background execution, concurrency 10, persisted child sessions in a folder per parent session (not listed in `/resume`), and `.output` transcripts.
- `/agents → Settings` writes the global file, so a change there shows up in this repository. If a project has its own `.pi/subagents.json`, it writes that file instead, which overrides the global one.
- Delegation is not gated by an enable tool: the main session may call `Agent` whenever the tool description suggests it. No agent description asks for proactive use.
- Runs have no deadline or default turn limit. Stop a child with `x` in `/agents → Running agents` or FleetView.
- The reviewer supports fixed-point diff reviews and current-state audits. Only diff reviews require the `code-review` skill and a fixed point.

Start a new Pi session after changing `config/pi/subagents.json` or agent definitions; tool schemas are registered at startup. Use `/agents` to inspect agent types, models, and settings.

## Nix distribution choice

Bootstrap uses the upstream nixos.org installer (`https://nixos.org/nix/install --daemon --yes`). This repo runs 100% open-source Nix with no downstream distribution.

How the pieces fit:

- The same installer path works for macOS and Linux.
- Upstream does not enable flakes by default. `modules/darwin/system.nix` enables `nix-command` and `flakes` declaratively. Bootstrap passes those features to its initial `nix run`; the Linux switch app also exports them through `NIX_CONFIG` because `nh` starts a separate Nix process.
- On macOS, nix-darwin owns Nix management: `modules/darwin/system.nix` sets `nix.enable = true`, so nix-darwin manages the daemon, `/etc/nix/nix.conf`, GC (`nix.gc`), and store optimisation (`nix.optimise`).
- Linux hosts run standalone Home Manager. `modules/nix.nix` manages the user Nix configuration after the first switch; the generated switch app supplies the experimental features needed to reach that point.

On first macOS bootstrap, `bootstrap.sh` invokes the repository's generated `bootstrap-<host>` app. That app runs `darwin-rebuild` from the locked `nix-darwin` input; subsequent switches use `nix run .#switch-work` or `nix run .#switch-personal`.

## Runtime trust boundaries

- Fresh-machine bootstrap can execute remote shell content from this repository, the upstream nixos.org Nix installer, and the Homebrew installer. Inspect first with `curl -fsSL https://raw.githubusercontent.com/soulwaxx/dotfiles/main/bootstrap.sh` when bootstrapping a machine you do not fully control yet.

- Claude Code is installed by executing Anthropic's installer from `https://claude.ai/install.sh` during activation when `~/.local/bin/claude` is absent.
- Darwin hosts with `dotfiles.kubernetes.enable` install the `modify-secret` krew plugin when missing. This depends on upstream network availability.
- Claude and pi MCP servers launch `npx`/`uvx` packages declared in `modules/mcp-servers.nix` at `@latest`, so each launch can run new upstream code (`aws-mcp` runs with AWS credentials).
- Claude permissions intentionally allow broad research and platform tooling. Treat `config/claude/settings.json` as the trust boundary for tool access.
- pi activation executes the upstream managed installer from `https://pi.dev/install.sh` without interactive prompts when `~/.local/bin/pi` is absent. The installer uses its release lockfile and removes a discovered legacy npm installation only after verifying the new release. Provider auth and MCP OAuth tokens remain runtime state under `~/.pi/` and are not managed by Nix.

## Local machine files (untracked)

These files hold host data that stays out of the repo. `bootstrap.sh` runs `local-files.sh`, which prompts for missing Git identity keys and writes them with mode 600. Every `switch-*` app runs the same check and only warns. Create the other files by hand. Skipped files do not break activation, but the features that read them lose that data.

All hosts:

- `~/.secrets` — environment variables and tokens, sourced by zsh. MCP configuration expects `GH_TOKEN`.
- `~/.zshrc.local` — machine-specific shell additions, sourced by zsh; not the primary override layer.

Personal and work hosts:

- `~/.gitconfig.personal` — personal Git identity. Personal hosts include it unconditionally; work hosts include it only for repos cloned through the `github.com-personal` SSH alias. The signing key path stays in Nix. Activation reads `user.email` from it for `~/.ssh/allowed_signers`. Create it before switching; without it, this configuration supplies no personal name or email and the personal signer entry is skipped.

  ```bash
  git config --file ~/.gitconfig.personal user.name "<personal-name>"
  git config --file ~/.gitconfig.personal user.email "<personal-email>"
  git config --file ~/.gitconfig.personal user.username "<personal-github-user>"
  chmod 600 ~/.gitconfig.personal
  ```

- `~/.ssh/git_personal` and `~/.ssh/git_personal.pub` — personal SSH signing key pair. Copy both; `ssh-keygen -y -f ~/.ssh/git_personal > ~/.ssh/git_personal.pub` recreates a missing public key. Activation reads the public key for `~/.ssh/allowed_signers`.
- Do not keep identity or signing settings in `~/.gitconfig`: Git reads it after the Home Manager config, so they override it. `local-files.sh` warns about them.

Work hosts:

- `~/.gitconfig.local` — work Git identity. Included before the personal-remote override. Activation also reads `user.email` from it as the work principal in `~/.ssh/allowed_signers`. The shared Git module does not supply `user.name`, so set it here.

  ```bash
  git config --file ~/.gitconfig.local user.name "<work-name>"
  git config --file ~/.gitconfig.local user.email "<work-email>"
  git config --file ~/.gitconfig.local user.username "<work-github-user>"
  chmod 600 ~/.gitconfig.local
  ```

- `~/.ssh/git` and `~/.ssh/git.pub` — work SSH signing key pair, the default signing key on work hosts.

- `~/.aws/config` — the `aws-mcp` server reads its profile allowlist from `aws configure list-profiles` at launch, read-only profiles first. Optionally set `AWS_MCP_PROFILE_FILTER` (ERE) in `~/.secrets` to narrow the list.
- `~/.zshrc.local` — also holds work VPN server aliases and the `dev-portal` function.
- `~/.config/claude-plugins.json` — team Claude Code marketplace checkout and the plugins to enable in Claude Code and pi. `repo` is optional and only clones a missing checkout. See [Claude Code plugins](#claude-code-plugins).

  ```json
  {"path": "~/workspace/<marketplace-repo>", "repo": "git@github.com:<org>/<marketplace-repo>.git", "plugins": ["<plugin>"]}
  ```


## Nix cheat sheet

| Command                                    | What it does                                                 |
| ------------------------------------------ | ------------------------------------------------------------ |
| `nix flake update`                         | Update all flake inputs (nixpkgs, home-manager, nix-darwin)  |
| `nix flake update nixpkgs`                 | Update only nixpkgs                                          |
| `nix flake check --all-systems`            | Validate the flake and run the `checks` test suite           |
| `nix run .#check-build`                    | Build every declared host output for this system             |
| `nix store gc`                             | Remove unused Nix store paths (free disk space)              |
| `nix store optimise`                       | Deduplicate identical files in the Nix store                 |
| `nix-collect-garbage -d`                   | Delete old generations and garbage collect                   |
| `nix search nixpkgs <package>`             | Search for a package                                         |
| `nix shell nixpkgs#<package>`              | Temporarily use a package without installing                 |
| `nix repl` then `:lf .`                    | Explore the flake interactively                              |

## License

MIT, see [`LICENSE`](LICENSE). Vendored and adapted shared skills keep their upstream license and copyright beside their source under `config/shared/skills/`. The extracted [obsidian-second-brain](https://github.com/soulwaxx/obsidian-second-brain) package carries its upstream MIT license and attribution.
