# Changelog

## 1.1.0 — 2026-12-17

- Added the `/game-screenshot` slash command (`commands/game-screenshot.md`), installed alongside the skill by both installers.
- Added zero-copy link mode (`--link` / `-Link`) that registers the kit path in the config `skills` array instead of copying files.
- Added `references/opencode-integration.md`: skill discovery and IDs, command usage, MCP setup via CLI or snippet, optional permission rules, and Code Mode tool naming.
- Aligned with OpenCode V2 behavior: `/reload` replaces restart instructions, config/MCP setup documents the `opencode mcp add` CLI, and JSON merge failures fall back safely with merge hints instead of aborting.
- Enriched the skill description with store-graphics discovery triggers and added a "prompt to install from the GitHub public repo" section to the README.

## 1.0.0 — 2026-12-17

- Initial installable OpenCode skill kit.
- Game reconnaissance, capture planning, curation, game-specific art direction, and QA workflow.
- Playwright MCP configuration reference and optional CLI capture helper.
- Deterministic Sharp/SVG promotional composition renderer.
- Contact sheet and image metadata inspection helpers.
- Windows PowerShell and macOS/Linux installers.
