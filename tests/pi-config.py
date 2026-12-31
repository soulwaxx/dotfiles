#!/usr/bin/env python3
"""Check the generated Pi packages, agents and billion-context wiring per host."""

import json
from pathlib import Path
import sys

fixtures, billion_file, permissions = (
    json.loads(Path(path).read_text()) for path in sys.argv[1:]
)

assert permissions["shellTools"]["bg_run"] == {
    "commandArgument": "command",
    "workdirArgument": "cwd",
}
assert billion_file["pi"]["inline"] is False, billion_file
assert billion_file["pi"]["subagents"] is False, billion_file
assert billion_file["autoUpdate"] is True, billion_file
assert billion_file["autoRestartOnUpdate"] is False, billion_file

assert "personal-mac" in fixtures and len(fixtures) > 1, fixtures.keys()


def check_link(host, link, name):
    assert link and link.startswith("ln -s /"), (host, name, link)
    assert link.endswith(f"/config/pi/{name} $out"), (host, name, link)


for host, fixture in fixtures.items():
    packages = fixture["settings"]["packages"]
    sources = [p["source"] if isinstance(p, dict) else p for p in packages]

    agents = fixture["agents"]
    expected = {"infra-reviewer", "researcher", "reviewer", "scout", "worker"}
    if fixture["darwin"]:
        expected.add("wiki-vault")
    assert set(agents) == {f"{name}.md" for name in expected}, (host, agents.keys())
    assert bool(fixture["wikiExtension"]) == fixture["darwin"], host
    for name, text in agents.items():
        if name == "wiki-vault.md":
            assert text.endswith("/.pi/agent/wiki-vault.generated.md $out"), text
            extension = fixture["wikiExtension"]
            assert "@soulwaxx/obsidian-second-brain/agents/pi/wiki-vault.md" in extension
            assert 'disallowed_tools: "web_enable"' in extension
            assert 'exclude_extensions: "builtin:mcp, pi-background"' in extension
            assert 'thinking: "medium"' in extension
            scout = agents["scout.md"].split("model: ")[1].splitlines()[0]
            assert f'model: "{scout}"' in extension
            continue
        frontmatter = text.split("---\n")[1].splitlines()
        # Without an ext: selector, pi-subagents exposes every extension tool.
        tools = next(line for line in frontmatter if line.startswith("tools:"))
        assert "ext:" in tools, (host, name, tools)
        assert [
            line for line in frontmatter if line.startswith("exclude_extensions:")
        ] == ["exclude_extensions: builtin:mcp, pi-background"], (host, name, frontmatter)

    billion_sources = [s for s in sources if "billion-context" in s]
    if host != "personal-mac":
        assert not billion_sources, (host, billion_sources)
        for key in ("service", "attach", "install", "billionLink"):
            assert fixture[key] is None, (host, key, fixture[key])
        continue

    assert billion_sources == ["npm:billion-context"], (host, billion_sources)
    check_link(host, fixture["billionLink"], "billion-context.json")

    service = fixture["service"]
    config = service["config"]
    assert service["enable"] and config["RunAtLoad"] and config["KeepAlive"], service
    node, entry, *args = config["ProgramArguments"]
    assert node.endswith("/bin/node"), node
    assert entry.endswith("/.pi/agent/npm/node_modules/billion-context/dist/index.js")
    assert args == ["start", "--host", "127.0.0.1", "--port", "8787"], args
    assert config["EnvironmentVariables"]["BILI_PI_BIN"].endswith("/.local/bin/pi")

    # The extension must attach to the same address the service listens on.
    assert (
        'process.env.BILLION_CONTEXT_ATTACH ??= "http://127.0.0.1:8787";'
        in fixture["attach"]
    ), fixture["attach"]
    assert "update --extension npm:billion-context" in fixture["install"]

print("pi-config: ok")
