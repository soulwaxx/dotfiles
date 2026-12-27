# dotfiles

Cross-platform Nix flakes, nix-darwin, Home Manager, and macOS Homebrew.
`flake.nix` owns hosts, outputs, apps, checks, and the dev shell. Shared agent
behavior lives in `config/shared/AGENTS.md`. README.md documents bootstrap,
local-only files, MCP, and Claude plugin wiring.

## Ownership

- `hosts/` selects profiles from `modules/profiles/`. Machine settings go in
  hosts, role behavior in `modules/host-specific/`, one module per tool in
  `modules/`. No shell hostname checks.
- macOS: nix-darwin owns system settings/Homebrew (user tools in
  `modules/homebrew-packages.nix`); Home Manager owns user configuration.
- Linux: standalone Home Manager, no Linuxbrew; CLI packages in
  `modules/linux/packages.nix`. Pinned Terraform: `modules/terraform.nix`.
- Edit hand-maintained files in `config/` (mostly out-of-store symlinks, live
  immediately). Generated pi `settings.json`/`mcp.json` change via Nix modules.
- Pi Roam (`modules/pi-roam`, `personal-mac` only) has no permission system;
  README "Pi Roam" lists the accepted gaps.
- `config/claude/settings.json`: activation resets live settings except runtime
  `pluginConfigs`.
- MCP servers: `modules/mcp-servers.nix`. Shared skills:
  `config/shared/skills/<name>/SKILL.md`, all explicit-only.
- `tests/` is executable verification, not agent instructions.

## Safety

- Never commit credentials, OAuth tokens, employer identifiers, or work skills.
  Secrets live in ignored `~/.secrets`; Git identities in `~/.gitconfig.local`
  (work) and `~/.gitconfig.personal`.
- Preserve the secret-access, catastrophic-operation, and external/destructive
  confirmation protections in `config/pi/permission-system.json` and
  `config/claude/settings.json`.

## Verification

Use `nix develop` for tooling. All gates are local; there is no CI.

```bash
nix run .#check        # Tests, all-host evaluation, formatting, static lint
nix run .#check-build  # Build all current-system host outputs
nix run .#fmt          # Format Nix (do not reformat unrelated files)
```

Run `check` before switching; add `check-build` for activation scripts,
generated files, MCP wiring, or module structure. Apply with
`nix run .#<host>`; use `--force-host-mismatch` only intentionally.

## Pitfalls

- Never use bare `exit` in `home.activation`: entries share one `set -eu`
  script. Wrap entries in functions and `return` from skip paths.
- Leave `nix.settings.auto-optimise-store` unset (races the daemon).
- Keep `nixpkgs` on `nixpkgs-unstable`, not `nixos-unstable`.
- Linux needs the user in Nix `trusted-users`, or user substituters are
  silently ignored.
- Homebrew cleanup uses `zap`: undeclared packages are removed.
- `stateVersion` values are compatibility levels, not package versions.
