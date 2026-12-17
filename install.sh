#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SOURCE="$SCRIPT_DIR/game-screenshot-studio"
SCOPE="project"
PROJECT_PATH="$PWD"
FORCE=0
INSTALL_TOOLS=0
INSTALL_BROWSER=0
ADD_MCP=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --global) SCOPE="global"; shift ;;
    --project) SCOPE="project"; if [[ $# -gt 1 && "$2" != --* ]]; then PROJECT_PATH="$2"; shift 2; else shift; fi ;;
    --force) FORCE=1; shift ;;
    --install-tools) INSTALL_TOOLS=1; shift ;;
    --install-browser) INSTALL_BROWSER=1; shift ;;
    --add-playwright-mcp) ADD_MCP=1; shift ;;
    --help) echo "Usage: ./install.sh [--global | --project [PATH]] [--force] [--install-tools] [--install-browser] [--add-playwright-mcp]"; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

[[ -f "$SOURCE/SKILL.md" ]] || { echo "Kit payload missing: $SOURCE" >&2; exit 1; }
if [[ "$SCOPE" == "global" ]]; then
  ROOT="$HOME/.config/opencode/skills"
else
  [[ -d "$PROJECT_PATH" ]] || { echo "Project path does not exist: $PROJECT_PATH" >&2; exit 1; }
  ROOT="$PROJECT_PATH/.opencode/skills"
fi
DEST="$ROOT/game-screenshot-studio"
mkdir -p "$ROOT"
if [[ -e "$DEST" ]]; then
  if [[ "$FORCE" -ne 1 ]]; then
    echo "Skill already exists at $DEST. Use --force to replace it (a timestamped backup will be kept)." >&2
    exit 1
  fi
  mv "$DEST" "$DEST.backup-$(date +%Y%m%d-%H%M%S)"
fi
cp -R "$SOURCE" "$DEST"
echo "Installed Game Screenshot Studio skill to: $DEST"

if [[ "$ADD_MCP" -eq 1 ]]; then
  if [[ "$SCOPE" == "global" ]]; then
    CONFIG_DIR="$HOME/.config/opencode"
    CANDIDATES=("$CONFIG_DIR/opencode.json" "$CONFIG_DIR/opencode.jsonc")
    DEFAULT_CONFIG="$CONFIG_DIR/opencode.json"
  else
    PROJECT_ROOT="$(cd -- "$PROJECT_PATH" && pwd)"
    CONFIG_DIR="$PROJECT_ROOT"
    CANDIDATES=("$PROJECT_ROOT/opencode.json" "$PROJECT_ROOT/opencode.jsonc" "$PROJECT_ROOT/.opencode/opencode.json" "$PROJECT_ROOT/.opencode/opencode.jsonc")
    DEFAULT_CONFIG="$PROJECT_ROOT/opencode.json"
  fi
  CONFIG=""
  for candidate in "${CANDIDATES[@]}"; do if [[ -f "$candidate" ]]; then CONFIG="$candidate"; break; fi; done
  if [[ -z "$CONFIG" ]]; then
    mkdir -p "$(dirname "$DEFAULT_CONFIG")"
    cat > "$DEFAULT_CONFIG" <<'JSON'
{
  "$schema": "https://opencode.ai/config.json",
  "mcp": {
    "servers": {
      "playwright": {
        "type": "local",
        "command": ["npx", "-y", "@playwright/mcp@latest"],
        "timeout": { "startup": 45000, "catalog": 30000, "execution": 120000 }
      }
    }
  }
}
JSON
    echo "Created OpenCode config with Playwright MCP: $DEFAULT_CONFIG"
  elif [[ "$CONFIG" == *.json ]]; then
    cp "$CONFIG" "$CONFIG.backup-$(date +%Y%m%d-%H%M%S)"
    python3 - "$CONFIG" <<'PY'
import json, sys
from pathlib import Path
p = Path(sys.argv[1])
data = json.loads(p.read_text(encoding='utf-8'))
mcp = data.setdefault('mcp', {})
servers = mcp.setdefault('servers', {})
if 'playwright' in servers:
    print('A Playwright MCP server already exists; left it unchanged.')
else:
    servers['playwright'] = {
        'type': 'local',
        'command': ['npx', '-y', '@playwright/mcp@latest'],
        'timeout': {'startup': 45000, 'catalog': 30000, 'execution': 120000}
    }
    p.write_text(json.dumps(data, indent=2) + '\n', encoding='utf-8')
    print(f'Added Playwright MCP to: {p}')
PY
  else
    echo "Found JSONC config; did not alter it. Merge the snippet from: $DEST/references/playwright-mcp.jsonc"
  fi
fi

if [[ "$INSTALL_TOOLS" -eq 1 || "$INSTALL_BROWSER" -eq 1 ]]; then
  command -v npm >/dev/null 2>&1 || { echo 'Install Node.js 20+ first.' >&2; exit 1; }
  (cd "$DEST/tools" && npm install)
  if [[ "$INSTALL_BROWSER" -eq 1 ]]; then (cd "$DEST/tools" && npx playwright install chromium); fi
fi

echo
echo 'Next:'
echo '  1. Restart OpenCode.'
echo '  2. Run /mcps and confirm Playwright is connected if MCP was configured.'
echo '  3. Ask: @game-screenshot-studio inspect this game and prepare a capture plan.'
