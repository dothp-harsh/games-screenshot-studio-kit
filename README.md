# Game Screenshot Studio for OpenCode

A reusable OpenCode skill kit for capturing genuine HTML5 game screenshots and turning selected frames into polished, game-specific promotional compositions — **without AI image generation**.

## What is included

- `game-screenshot-studio/SKILL.md` — main OpenCode skill and end-to-end workflow.
- `game-screenshot-studio/references/` — capture workflow, design rubric, composition guidance, report template, and current Playwright MCP config snippet.
- `game-screenshot-studio/tools/capture.mjs` — direct Playwright capture helper with safe, declarative action plans.
- `game-screenshot-studio/tools/compose.mjs` — deterministic PNG composition renderer using Sharp + SVG.
- `game-screenshot-studio/tools/contact-sheet.mjs` — review multiple images side by side.
- `game-screenshot-studio/tools/inspect.mjs` — inspect dimensions, formats, alpha, and file size.
- `game-screenshot-studio/examples/` — example design-system, capture action, and composition JSON files.
- `Install-GameScreenshotStudio.ps1` and `install.sh` — project or global skill installers.

## Fast install — Windows PowerShell

Extract the ZIP, open PowerShell in the extracted folder, then install into the current game project:

```powershell
.\Install-GameScreenshotStudio.ps1 -Scope Project
```

Install globally for all projects instead:

```powershell
.\Install-GameScreenshotStudio.ps1 -Scope Global
```

Install the skill and add the Playwright MCP server to the project's OpenCode config (the installer backs up valid JSON before editing; JSONC is left untouched with a merge instruction):

```powershell
.\Install-GameScreenshotStudio.ps1 -Scope Project -AddPlaywrightMcp
```

Install local helper dependencies and the Chromium browser as well:

```powershell
.\Install-GameScreenshotStudio.ps1 -Scope Project -InstallTools -InstallChromium -AddPlaywrightMcp
```

For an existing skill folder, use `-Force`; the installer moves the old folder to a timestamped backup before replacing it.

## Fast install — macOS / Linux

```bash
./install.sh --project
```

Or global:

```bash
./install.sh --global
```

Install tools/browser and configure Playwright MCP when possible:

```bash
./install.sh --project --install-tools --install-browser --add-playwright-mcp
```

## First use in OpenCode

1. Restart/reload OpenCode.
2. If Playwright MCP was configured, run `/mcps` and verify the `playwright` server is connected.
3. In a game project, ask:

   `@game-screenshot-studio inspect this game, identify its visual identity and mechanics, and prepare a genuine gameplay screenshot plan. Do not change the game.`

4. After capture planning, ask it to explore the real game, capture a shortlist, curate the strongest frames, then design the promotional set.
5. Ask for raw gameplay captures and designed promotional graphics as separate deliverables.

The skill is designed to be reused in different game repositories. It will generate a new design profile for each game rather than applying one fixed visual template to all projects.

## Install helper dependencies manually

If you did not ask the installer to install them, run this once from the installed skill's tools folder:

```bash
npm install
npx playwright install chromium
```

Node.js 20+ is required. Playwright MCP can download its own browser on first use, so a local Playwright install is only needed for the included CLI capture helper.

## Direct helper usage

Capture a local game:

```bash
node tools/capture.mjs --url http://localhost:5173 --out screenshots/raw/desktop --name menu --width 1920 --height 1080 --wait-ms 1200
```

Build a deterministic promotional image:

1. Copy `examples/composition.example.json` to `screenshots/designed/specs/feature-01.json`.
2. Adjust the source/output paths, colors, typography, copy, and layout using the actual game UI.
3. Run:

```bash
node tools/compose.mjs --spec screenshots/designed/specs/feature-01.json
```

Create a contact sheet:

```bash
node tools/contact-sheet.mjs --input screenshots/designed/set-01 --output screenshots/reports/contact-sheet.png
```

Inspect images:

```bash
node tools/inspect.mjs screenshots/designed/set-01
```

### Layout options

- `hero-left` — text left, gameplay right.
- `hero-right` — gameplay left, text right.
- `centered` — large centered gameplay frame.
- `split-panel` — game-colored text panel beside gameplay.

Each image is driven by an editable JSON spec. The renderer also exports an editable SVG companion by default: its text, frames, and decorations remain vector objects, while the original gameplay capture is embedded as an image. Open the SVG in Inkscape for optional finishing. Use a restrained game-matching style; these are layout primitives, not one-size-fits-all templates.

## Important distinctions

- **Raw gameplay screenshots** remain unmodified and are appropriate for gameplay evidence.
- **Designed promotional images** may add typography, frames, color fields, and limited decorative elements but must be saved separately and remain based on a real capture.
- No AI image-generation or generative-fill service is used by this kit.
- The compositor is deterministic: the exact same source and spec produce the same designed structure, subject to library/font rendering differences.

## OpenCode / Playwright references

The kit follows the current OpenCode v2 skill layout and MCP server configuration:

- OpenCode skills: https://opencode.ai/docs/skills
- OpenCode MCP servers: https://opencode.ai/docs/mcp-servers/
- Playwright MCP setup: https://playwright.dev/docs/getting-started-mcp
- Playwright MCP screenshot tool: https://playwright.dev/mcp/tools/screenshots

See `game-screenshot-studio/references/playwright-mcp.jsonc` for the exact config snippet.
