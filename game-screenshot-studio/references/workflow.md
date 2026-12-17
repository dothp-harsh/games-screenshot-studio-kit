# Production workflow reference

## Recommended phases

### Phase A — Reconnaissance

1. Read the README/project instructions and inspect package scripts.
2. Identify the local game URL and run command; ask only if a required credential or destructive action blocks progress.
3. Inspect the game entry point, UI components, stylesheet/theme tokens, font declarations, and asset folders.
4. Open the running game in Playwright MCP and observe the initial state.
5. Record real controls and supported viewport behavior.

### Phase B — Capture

1. Use a fixed desktop viewport as the primary capture size.
2. Navigate and interact through real controls.
3. Capture genuine raw frames to `screenshots/raw/`.
4. Repeat on mobile/tablet only if the game actually supports those layouts.
5. Keep a small capture log with state, action path, viewport, and source image.

### Phase C — Art direction

1. Review the raw frames together.
2. Identify 3–6 distinct strongest moments, unless the user's brief requires another number.
3. Extract design tokens from the running UI and source assets.
4. Build a one-page design profile (palette, type, geometry, motifs, tone).
5. Select one composition pattern per frame; coordinate layouts as a set.
6. Keep copy concise and factually supported by the project.

### Phase D — Rendering and QA

1. Create a JSON spec for each design.
2. Render with `compose.mjs`.
3. Build a contact sheet and compare candidates.
4. Check each image at full size and reduced size.
5. Run image metadata validation.
6. Fix problems in the JSON spec and rerender.
7. Leave raw captures unchanged.

### Phase E — Handoff

1. Put approved designed assets in `screenshots/designed/`.
2. Keep the source screenshot path in every composition spec.
3. Write the report and identify limitations.
4. If store-specific dimensions are requested, verify the destination platform's current requirements rather than assuming a generic size.

## Playwright MCP use

Use the connected server's actual advertised tools. The common loop is:

1. Navigate to the local URL.
2. Take an accessibility snapshot and a visual screenshot.
3. Use snapshot references for DOM controls; use coordinate input/vision tools only when the game UI is canvas-rendered and DOM references are unavailable.
4. Perform one or a small number of interactions.
5. Snapshot again and verify the target state.
6. Wait for transitions/animations; capture with screenshot tool.

For canvas/WebGL games, DOM snapshots may not describe the game board. Use screenshots to inspect the render and normal mouse/keyboard controls to play. Do not infer state from an empty accessibility tree.

## Capture quality defaults

- PNG for raw and designed output.
- Device scale 1 for consistent 1920×1080 output unless high-DPI capture is specifically needed.
- Wait for `document.fonts.ready` where possible and wait for image/network loading to settle, but do not wait forever on games with continuous network activity.
- Do not use full-page screenshots for a fixed-canvas game unless the page itself is the subject.
- Keep one canonical capture per state and viewport. Add variants only when there is a real reason.
