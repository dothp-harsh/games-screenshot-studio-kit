# OpenCode integration reference

How this skill, its command, and its optional MCP server plug into OpenCode V2. Follow the current docs at https://opencode.ai/docs/ when something here and the docs disagree.

## Skill discovery and ID

- The skill ID is derived from the path, not the frontmatter `name`. This kit's ID is `game-screenshot-studio` (lowercase kebab-case, matching its directory).
- Install locations:
  - Project: `.opencode/skills/game-screenshot-studio/`
  - Global: `~/.config/opencode/skills/game-screenshot-studio/`
- Load it by mentioning `@game-screenshot-studio` in a prompt, or let the model call the `skill` tool with `"id": "game-screenshot-studio"`.
- Supporting files (`references/`, `tools/`, `examples/`) are not loaded automatically; the skill body directs the model to read them on demand.

## Slash command

With `commands/game-screenshot.md` installed, run:

```text
/game-screenshot inspect this game and prepare a capture plan
/game-screenshot
```

The command expands into a prompt that loads the skill and applies it to `$ARGUMENTS`; with no arguments it runs the opening recon-and-plan phase only.

## Playwright MCP setup

Recommended (CLI preserves unrelated config):

```sh
opencode mcp add playwright -- npx -y @playwright/mcp@latest
opencode mcp list
```

Add `--global` to make the server available in every project. Verify inside OpenCode with `/mcps`; the server should show `connected`.

Fallback: merge `references/playwright-mcp.jsonc` into `opencode.json` / `opencode.jsonc` by hand. The installers can do this for valid JSON configs and leave JSONC untouched with a merge instruction.

Notes:

- Under the default Code Mode, MCP tools are grouped as `tools.playwright.*` inside `execute`. Set `"codemode": false` on the server if tools must stay on the provider's native tool list.
- Config changes hot-reload on save; run `/reload` to force a reload. No restart is needed.

## Link mode (zero-copy install)

Instead of copying the skill folder, both installers can register this repository as a skill source by appending its path to the `skills` array in config:

```jsonc
{
  "$schema": "https://opencode.ai/config.json",
  "skills": ["/absolute/path/to/games-screenshot-studio-kit"]
}
```

Kit updates then apply on the next reload without reinstalling. Relative `skills` paths resolve from OpenCode's active working directory, so the installers write absolute paths.

## Optional permissions

Defaults allow most actions; add rules only to match a restricted setup:

```jsonc
{
  "$schema": "https://opencode.ai/config.json",
  "permissions": [
    { "action": "skill", "resource": "game-screenshot-studio", "effect": "allow" },
    { "action": "shell", "resource": "node tools/*", "effect": "allow" },
    { "action": "shell", "resource": "npm install", "effect": "allow" },
    { "action": "shell", "resource": "npx playwright *", "effect": "allow" }
  ]
}
```

`shell` resources are raw command strings; patterns match the whole command. Keep allowlists narrow — `shell` runs with the host user's authority.
