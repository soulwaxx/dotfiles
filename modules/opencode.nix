# OpenCode (v2 config format). Homebrew installs the binary (workBrews in
# modules/homebrew-packages.nix); this module mirrors the production harness
# setup from config/shared and the pi permission system, so OpenCode starts
# with the same instructions, skills, agents, MCP servers and guards.
#
# Providers and models are deliberately absent: OpenCode is launched with a
# per-use config overlay (OPENCODE_CONFIG), and agents carry no `model`, so
# subagents inherit the session model.
{
  pkgs,
  config,
  lib,
  ...
}:

let
  dotfiles = config.dotfiles.path;
  home = config.home.homeDirectory;
  jsonFormat = pkgs.formats.json { };

  # Pi permission rules (config/pi/permission-system.json) translated to
  # OpenCode rules. OpenCode uses the last matching rule, while Nix attrsets are
  # alphabetical, so rules are ordered by the number of literal characters:
  # broad patterns first, specific ones last. `*` defaults are skipped because
  # OpenCode's base policy already allows everything not listed.
  piPermission = (lib.importJSON ../config/pi/permission-system.json).permission;
  literalLength = pattern: lib.stringLength (lib.replaceStrings [ "*" ] [ "" ] pattern);
  bySpecificity = lib.sort (a: b: literalLength a.resource < literalLength b.resource);
  mkRules =
    action: rules:
    lib.mapAttrsToList (resource: effect: { inherit action resource effect; }) (
      lib.filterAttrs (resource: _: resource != "*") rules
    );
  # Pi lists MCP tools twice (pi and Claude-style `mcp__` names). OpenCode names
  # MCP actions `<server>_<tool>`, which the pi-style patterns already match.
  mcpRules = lib.mapAttrsToList (action: effect: {
    inherit action effect;
    resource = "*";
  }) (lib.filterAttrs (name: _: name != "*" && !(lib.hasPrefix "mcp__" name)) piPermission.mcp);
  # OpenCode keeps provider and MCP OAuth credentials in its data directory,
  # the counterpart of pi's auth.json and mcp-auth.json denies.
  ownCredentials =
    lib.concatMap
      (action: [
        {
          inherit action;
          resource = "~/.local/share/opencode/*";
          effect = "deny";
        }
      ])
      [
        "read"
        "edit"
      ];
  permissions =
    bySpecificity (mkRules "shell" piPermission.bash)
    ++ bySpecificity (mkRules "read" piPermission.path ++ mkRules "edit" piPermission.path)
    ++ ownCredentials
    ++ mcpRules;

  # Shared MCP servers (modules/mcp-servers.nix) in OpenCode's v2 shape.
  # Claude/pi `${VAR}` header references become OpenCode `{env:VAR}`.
  toEnvRef = value: builtins.replaceStrings [ "\${" ] [ "{env:" ] value;
  toServer =
    server:
    if server ? url then
      {
        type = "remote";
        inherit (server) url;
      }
      // lib.optionalAttrs (server ? headers) {
        headers = lib.mapAttrs (_: toEnvRef) server.headers;
        # Header-authenticated servers do not use OAuth.
        oauth = false;
      }
    else
      {
        type = "local";
        command = [ server.command ] ++ (server.args or [ ]);
        # Run local servers once from home instead of once per project.
        cwd = "~";
      }
      // lib.optionalAttrs ((server.env or { }) != { }) { environment = server.env; };
  mcpServers = lib.mapAttrs (_: toServer) (
    (import ./mcp-servers.nix { inherit lib pkgs; }).mkServers config
  );

  settings = {
    "$schema" = "https://opencode.ai/config.json";
    # Homebrew owns upgrades (brew-upgrade / cfg-upgrade).
    update = "disable";
    share = "disabled";
    inherit permissions;
    mcp.servers = mcpServers;
  }
  # Package skills pi installs (modules/pi.nix), e.g. the Obsidian wiki skills.
  // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
    skills = [ "${home}/.pi/agent/npm/node_modules/@soulwaxx/obsidian-second-brain/skills" ];
  };

  readOnly = [
    {
      action = "edit";
      resource = "*";
      effect = "deny";
    }
  ];
  skillPath = name: "${home}/.config/opencode/skills/${name}/SKILL.md";

  # Same prompts and descriptions as the Claude and pi agents
  # (modules/claude/default.nix, modules/pi.nix).
  agents = {
    scout = {
      description = "Use for read-only codebase investigation that traces behavior, locates relevant files, callers, and tests, and returns cited evidence.";
      permissions = readOnly;
      prompt = builtins.readFile ../config/shared/agents/scout.md;
    };
    reviewer = {
      description = "Use for read-only diff reviews against an explicit fixed point, or current-state audits of named files, configuration, or behavior against supplied criteria.";
      permissions = readOnly;
      prompt = ''
        For diff reviews only, read ${skillPath "code-review"} and follow it as the review contract.

      ''
      + builtins.readFile ../config/shared/agents/reviewer.md;
    };
    researcher = {
      description = "Use for read-only local and web research on a bounded question; return inspected primary-source citations, findings, and unknowns without editing or publishing.";
      permissions = readOnly;
      prompt = ''
        Read ${skillPath "research"} for its sourcing and verification rules. Return the brief in your response; do not follow its file-writing steps.

      ''
      + builtins.readFile ../config/shared/agents/researcher.md;
    };
    infra-reviewer = {
      description = "Use for read-only operational-risk review of Terraform/OpenTofu, Kubernetes/GitOps, and infrastructure security; verify official docs and report evidence-backed findings without applying changes.";
      permissions = readOnly;
      prompt = ''
        Read ${skillPath "infra-review"} and follow it as the review contract.

      ''
      + builtins.readFile ../config/shared/agents/infra-reviewer.md;
    };
    worker = {
      description = "Use for an already well-scoped implementation task with clear success criteria; make minimal edits and run focused verification.";
      permissions = [ ];
      prompt = builtins.readFile ../config/shared/agents/worker.md;
    };
  };

  # Frontmatter is JSON, which is valid YAML, so no YAML generator is needed.
  mkAgentFile =
    name: agent:
    pkgs.writeText "opencode-agent-${name}.md" ''
      ---
      description: ${builtins.toJSON agent.description}
      mode: subagent
      ${lib.optionalString (agent.permissions != [ ]) "permissions: ${builtins.toJSON agent.permissions}"}
      ---
      ${agent.prompt}
    '';
in
{
  xdg.configFile = {
    "opencode/opencode.json" = {
      source = jsonFormat.generate "opencode.json" settings;
      force = true;
    };
    # Symlinked so edits take effect without a rebuild, as for Claude and pi.
    "opencode/AGENTS.md".source =
      config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/shared/AGENTS.md";
    "opencode/skills".source = config.lib.file.mkOutOfStoreSymlink "${dotfiles}/config/shared/skills";
  }
  // lib.mapAttrs' (
    name: agent:
    lib.nameValuePair "opencode/agents/${name}.md" {
      source = mkAgentFile name agent;
      force = true;
    }
  ) agents;

  # OpenCode also reads ~/.claude/skills and ~/.claude/CLAUDE.md for Claude
  # Code compatibility. Both point at the same config/shared files, so skip
  # them rather than loading every skill twice.
  home.sessionVariables.OPENCODE_DISABLE_CLAUDE_CODE = "1";
}
