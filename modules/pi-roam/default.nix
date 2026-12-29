# Pi Roam: experimental browser-based Pi server, alongside the pi CLI
# (modules/pi.nix). Imported by hosts/personal-mac.nix only. Started by hand and
# bound to localhost; README "Pi Roam" lists the accepted security gaps.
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
  link = path: config.lib.file.mkOutOfStoreSymlink "${dotfiles}/${path}";
  # Pi Roam needs Node >= 26.15.1; the pinned nixpkgs may lag behind Homebrew.
  nodeBin = "/opt/homebrew/opt/node@26/bin";
  provider = config.dotfiles.pi.defaultProvider;

  launcher = pkgs.writeShellScript "pi-roam" ''
    export PI_ROAM_NODE_BIN=${nodeBin}
    exec ${pkgs.bash}/bin/bash ${./pi-roam.sh} "$@"
  '';

  # Packages pi installs (modules/pi.nix); `pi update` upgrades them for both.
  piPackages = "${home}/.pi/agent/npm/node_modules";

  piJson = {
    host = "127.0.0.1";
    # The wiki: read tools, skills, recall and checks on wiki pages. It uses the
    # same package and properties.json as pi (modules/obsidian-second-brain.nix).
    plugins.sources = [ "${piPackages}/@soulwaxx/obsidian-second-brain" ];
    kinds = {
      "pi.sessions.defaults".value.model = {
        provider.thing = "pi.providers.${provider}:${provider}";
        model = config.dotfiles.pi.defaultModel;
        thinking = "medium";
      };
      # A repository's .pi/mcp.json could start programs as soon as it is opened.
      "pi.mcp.files".value = {
        machineFile = true;
        projectFile = false;
      };
    };
  };

  # Declares the default provider so piJson can name it; sign-in stays manual.
  # An entry must set something: authHeader = false is the built-in behaviour.
  modelsJson.providers.${provider}.authHeader = false;

  # GitHub is absent: Pi Roam accepts neither headers here nor a
  # registered OAuth client, so agents use gh.
  mcpJson.mcpServers = {
    # Uses pi's web-search.json.
    web = {
      command = "${nodeBin}/node";
      args = [ "${piPackages}/pi-web-access/dist/mcp-cli.js" ];
    };
  };

  skillsDir = "${home}/.config/pi/skills";
  agents = import ../lib/subagents.nix { inherit lib config; };
  agentTools =
    agent:
    # Bash is the only way to search files, so the read-only profiles have it too;
    # their prompts, not Pi Roam, keep them from changing anything.
    [
      "read"
      "bash"
    ]
    ++ lib.optional agent.web "mcp__web"
    ++ lib.optionals agent.write [
      "write"
      "edit"
    ];
  modelId = agent: lib.last (lib.splitString "/" agent.model);

  # Pi Roam has no named agent profiles, so this skill tells the main agent how
  # to spawn each one. Pi Roam enforces the tools list only once it is passed.
  subagentsSkill = ''
    ---
    name: subagents
    description: Profiles for the scout, reviewer, researcher, infra-reviewer and worker subagents. Read before starting any subagent.
    ---
    Start subagents only with one of these profiles.

    | Profile | Use | Model | Thinking | Tools |
    | --- | --- | --- | --- | --- |
    ${lib.concatStringsSep "\n" (
      lib.mapAttrsToList (
        name: agent:
        "| ${name} | ${agent.description} | ${modelId agent} | ${agent.thinking} | `${builtins.toJSON (agentTools agent)}` |"
      ) agents
    )}

    Always pass `tools` exactly as listed. Left out, the subagent gets all of yours, including write and edit.

    ```ts
    const model = "<Model>";
    const rows = await tools.pi__providers__model_provider__models({ query: model });
    const row = rows.find((r) => r.models.some((m) => m.model === model));
    await tools.pi__subagents__tools__spawn({
      name: "<profile>-<topic>",
      task: "First read ${skillsDir}/subagents/profiles/<profile>.md and follow it as your role.\n\n<task>",
      model: { provider: row.provider, model, thinking: "<Thinking>" },
      tools: [/* Tools */],
    });
    ```

    - If no provider offers the model, leave out `model` to use yours, and tell the user.
    - Subagents start without this conversation: give the goal, scope, paths and success criteria.
    - Only worker may change files or state. The others have bash for searching and read-only commands such as git diff and git log; say so in the task.
    - GitHub access is yours alone: use `gh` yourself, and do not ask subagents to.
    - Never run two workers in one folder at once.
  '';

  sharedDir =
    names: target: source:
    lib.genAttrs' names (
      name: lib.nameValuePair "pi/${target}/${name}" { source = link "${source}/${name}"; }
    );
in
{
  home = {
    file.".local/bin/pi-roam".source = launcher;

    # First install only; `pi-roam update` upgrades. Best effort: an npm outage
    # must not fail the switch for an optional tool.
    activation.installPiRoam = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      if [[ ! -L "$HOME/.local/share/pi-roam/current" ]]; then
        verboseEcho "pi-roam: installing the latest stable version"
        run ${launcher} update || echo "pi-roam: WARN: install failed; run 'pi-roam update'" >&2
      fi
    '';
  };

  xdg.configFile = {
    "pi/server/default/pi.json".source = jsonFormat.generate "pi-roam-pi.json" piJson;
    "pi/server/default/models.json".source = jsonFormat.generate "pi-roam-models.json" modelsJson;
    "pi/mcp.json".source = jsonFormat.generate "pi-roam-mcp.json" mcpJson;
    "pi/AGENTS.md".source = link "config/shared/AGENTS.md";
    "pi/prompts/init.md".source = link "config/pi/prompts/init.md";
    "pi/skills/subagents/SKILL.md".text = subagentsSkill;
  }
  # Linked one by one, unlike pi's: a Roam-only skill sits beside them. A new
  # shared skill or prompt therefore needs a switch to appear in Pi Roam.
  // sharedDir (lib.attrNames (
    builtins.readDir ../../config/shared/skills
  )) "skills" "config/shared/skills"
  // sharedDir (lib.attrNames (
    builtins.readDir ../../config/shared/prompts
  )) "prompts" "config/shared/prompts"
  // lib.mapAttrs' (
    name: agent:
    lib.nameValuePair "pi/skills/subagents/profiles/${name}.md" { text = agent.mkPrompt skillsDir; }
  ) agents;
}
