---
name: Game Screenshot Studio
description: Explore HTML5 games, capture genuine gameplay, and art-direct promotional screenshots, store graphics, Steam capsules, thumbnails, banners, and screenshot sets with deterministic compositions and no AI image generation.
---

# Game Screenshot Studio

Use this skill when asked to capture, curate, design, or prepare screenshots, promotional screenshot sets, store graphics, thumbnails, banners, or capsule art for a game project. Skill ID: `game-screenshot-studio` (load it with the `skill` tool or mention `@game-screenshot-studio`; the `/game-screenshot` command runs the same workflow).

## Non-negotiable principles

1. **Capture real gameplay.** Use the running game and its real controls. Never fabricate game states, UI, mechanics, scores, player counts, level counts, or features.
2. **Separate evidence from marketing.** Preserve untouched captures in `screenshots/raw/`. Export designed promotional images to `screenshots/designed/`. Never pass a designed image off as an unedited gameplay screenshot.
3. **No AI image generation.** Do not use image-generation models, generative fill, or synthetic image creation. Use actual game captures/assets plus deterministic HTML, CSS, SVG, and raster compositing.
4. **Game-specific art direction.** Derive the palette, typography, shape language, UI motifs, and tone from the actual game. Avoid imposing a generic template across unrelated games.
5. **Natural, restrained design.** Add a design element only when it improves hierarchy, context, or composition. Keep gameplay as the hero. Do not clutter empty space just because it is empty.
6. **Do not change the game.** Inspect and capture. Do not edit gameplay code, game assets, or levels unless the user separately asks.
7. **Verify every state.** After interactions, inspect the resulting page and confirm the expected level/state before capture. Do not infer success from a click alone.

## Tooling and files

This skill ships with local helpers in `tools/` relative to this file:

- `capture.mjs` — optional direct Playwright CLI capture runner.
- `compose.mjs` — deterministic screenshot-to-promo composition renderer using Sharp and SVG.
- `contact-sheet.mjs` — builds a contact sheet for reviewing a batch.
- `inspect.mjs` — validates image dimensions and reports metadata.
- `package.json` — local tool dependencies.

Read `references/workflow.md`, `references/design-rubric.md`, and `references/composition-patterns.md` before doing a full production run. Example JSON files are in `examples/`. `references/opencode-integration.md` documents how this skill, its command, and its MCP config plug into OpenCode (discovery, loading, permissions, Code Mode tool naming).

The primary browser integration is Playwright MCP. Verify it is connected with `/mcps`. If connected, use its normal navigation, snapshot, click, keyboard, mouse, wait, and screenshot tools. Do not assume exact tool names from memory: inspect the tools exposed by the connected server. Under OpenCode's default Code Mode the tools are grouped under `tools.playwright.*` inside `execute`; they appear as native tools only when the server sets `"codemode": false`. For complex game interactions, prefer normal Playwright MCP actions that can be observed and verified. Use direct CLI capture only when helpful or when MCP is unavailable.

## Workflow

### 1. Understand the game before designing anything

Inspect the project and identify:

- Framework/build tool and the correct local run command.
- Entry URL and whether the game is canvas-based, DOM-based, WebGL, or a hybrid.
- Actual game modes, menus, levels, controls, win/fail/pause states, and responsive behavior.
- Existing screenshots, art assets, UI components, CSS variables, font files, and design tokens.
- The real game title and any accurate short description supplied by the project.

Start the game using its documented development command. Avoid changing its source. Wait for the page, fonts, textures, and assets to finish loading before interacting.

### 2. Build a capture plan

Use a consistent viewport per output set. Default starting targets:

| Use | Viewport |
|---|---:|
| Desktop landscape | 1920 × 1080 |
| Compact desktop | 1366 × 768 |
| Tablet landscape | 1024 × 768 |
| Mobile portrait | 390 × 844 |

Select states that communicate the game clearly, where they genuinely exist:

- Title/menu screen.
- Level or mode selection.
- Two or more distinctive gameplay moments.
- A mechanic that makes the game unique.
- Win/victory state.
- Failure/game-over or retry state, if present.
- Pause/settings, if present.
- Mobile layout, if supported.

Do not force every category. A small set of excellent, distinct frames is better than a large repetitive set. For puzzles, show different meaningful board states, not several nearly identical screenshots. For action games, show readable action without motion blur or effects hiding the mechanic.

### 3. Explore and capture genuine gameplay

- Use the game's actual controls and legal gameplay paths.
- Use accessibility snapshots/DOM inspection where useful; use screenshots to judge visual composition and canvas rendering.
- Confirm that the game has reached the intended state before saving.
- Wait for transitions and animations to settle. Capture a stable frame, not a half-transition.
- Capture each final raw frame as PNG at the target viewport. Keep browser chrome and devtools out of the image.
- Avoid a cursor obscuring important content. If hiding the cursor, make sure this does not remove an in-game pointer mechanic or visual feedback.
- Use filenames that identify the true state, e.g. `menu-desktop-1920x1080.png`, `level-03-midgame-desktop.png`, `victory-mobile-390x844.png`.
- Keep notes about how each state was reached so it can be reproduced.

Default folder structure:

```text
screenshots/
  raw/
    desktop/
    tablet/
    mobile/
  selected/
  designed/
    set-01/
    thumbnails/
    banners/
  qa/
  reports/
```

### 4. Curate before designing

Review all raw captures together. Score candidates with `references/design-rubric.md`. Select images that differ in gameplay information, composition, and emotional tone. Reject frames with loading states, debug overlays, unreadable UI, accidental cursor placement, clipping, repeated content, or unclear mechanics.

Create a short shot list with:

- Filename and actual in-game state.
- What gameplay feature it communicates.
- Why it is visually strong.
- Any crop/viewport limitations.

Do not crop away important gameplay content merely to make a layout easier.

### 5. Extract the game's design language

Inspect source styles and actual UI assets. Record a compact game design profile before authoring promotional graphics:

- Primary, secondary, surface, text, and accent colors (use sampled/defined values, not guesses).
- Font families and weights actually used in the game.
- Corner radii, line weights, button shapes, borders, icon style, and recurring motifs.
- Whether the game feels playful, minimal, retro, cozy, tense, arcade-like, cinematic, etc.
- Which visual elements are distinctive enough to reuse, and which must remain unique to gameplay.

Store this profile in `screenshots/designed/design-system.json`, using `examples/design-system.example.json` as a starting point. Do not invent a logo, game icon, or brand symbol. Reuse supplied assets only when permitted and when they fit naturally.

### 6. Art-direct the promotional set

Use a hybrid approach: select a suitable composition pattern, then customize it to the game's identity. Read `references/composition-patterns.md`.

Possible deliverables:

- **Gameplay screenshots:** raw, unaltered captures.
- **Designed promotional screenshots:** actual gameplay capture plus a restrained designed frame, title, supporting copy, and optional labels.
- **Thumbnail:** one strong focal gameplay moment with very short, accurate text if text is useful.
- **Banner:** a wider composition that preserves the game's key visual and leaves intentional safe space.

Rules for natural-looking work:

- The actual gameplay image should remain the largest and most informative element.
- Keep text brief. Prefer a strong headline and one supporting line over paragraphs.
- Use real UI/gameplay assets when a motif is needed; do not invent fake controls, buttons, badges, scores, or interface panels.
- Use the game's real typography where available. If exact font rendering is unavailable in the local compositor, choose a close system font and record that limitation.
- Maintain consistent margins, alignments, corner radii, and spacing across a set.
- Use one main accent color and a restrained supporting palette.
- Gradients, shadows, glow, texture, and decoration are optional. Keep them subtle and use them only when consistent with the game's visual language.
- Do not cover the game title, important pieces, UI, score, action, or interaction targets.
- Use negative space intentionally. Avoid visual noise and gratuitous decorative shapes.
- Promotional copy must be accurate and must not claim unimplemented features.

### 7. Render with the included composition tool

Install the helper dependencies once from this skill's `tools/` directory:

```bash
npm install
npx playwright install chromium
```

Run the renderer with a JSON spec based on `examples/composition.example.json`:

```bash
node tools/compose.mjs --spec examples/composition.example.json
```

The spec's `source` and `output` paths are resolved relative to the spec file. Create a fresh spec per final image. Do not overwrite raw captures. By default, the renderer also writes a matching editable `.svg` companion with vector text/shapes and the gameplay capture embedded as an image; open that SVG in Inkscape for optional finishing.

Available layout presets: `hero-left`, `hero-right`, `centered`, and `split-panel`. The renderer supports a custom screenshot rectangle and custom content placement; use the spec rather than hard-coding one layout for every game. It outputs PNG and uses SVG for deterministic text, background, frame, and accents. It does not generate imagery.

Optional direct browser capture:

```bash
node tools/capture.mjs --url http://localhost:5173 --out screenshots/raw/desktop --name menu --width 1920 --height 1080 --wait-ms 1200
```

For deterministic interactions, supply an actions JSON file based on `examples/capture-actions.example.json`. Do not write arbitrary page-evaluation scripts into a capture plan.

### 8. Review and iterate

Create a contact sheet from designed outputs:

```bash
node tools/contact-sheet.mjs --input screenshots/designed/set-01 --output screenshots/reports/contact-sheet.png
```

Inspect every final image at full size and as a small thumbnail. Check:

- The gameplay remains genuine and legible.
- Text hierarchy, spelling, contrast, and safe margins.
- No clipping, awkward line breaks, overlaps, accidental cropping, or hidden controls.
- Added elements look native to this specific game's style.
- All images in a set feel related without being clones.
- Thumbnail remains readable when reduced.
- Banner safe areas do not hide essential material on common crops.

Use `inspect.mjs` to check basic image dimensions. Revise specs and rerender rather than manually painting raster layers. Produce at least two meaningfully different composition candidates when a designed promo is requested, compare them, and keep only the stronger one(s). Do not create arbitrary variations that add no value.

### 9. Deliver and report

Create `screenshots/reports/screenshot-report.md` using `references/report-template.md`. Include:

- Raw captures and selected images.
- Actual game states reached and how they were verified.
- Viewport dimensions and output formats.
- Designed assets created and which raw capture each design uses.
- Design decisions and any approximated fonts/assets.
- QA issues found, limitations, and items not captured.
- Exact output paths.

Do not claim complete coverage if a level/state was inaccessible. Do not claim files were captured or rendered unless they exist and have been inspected.

## Safety and permission boundaries

- Never upload source code, game assets, or screenshots to third-party services unless the user explicitly authorizes it.
- Do not use a user account, paid service, or external platform submission workflow without permission.
- Do not remove watermarks or platform branding from third-party content.
- Do not alter screenshots submitted as factual gameplay evidence. Promotional artwork must be clearly stored separately.
- Before installing optional global tools or changing global OpenCode config, explain the change and ask for permission. The provided installers only copy this skill; helper dependencies are installed separately by running `npm install` in `tools/`.
