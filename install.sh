#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SOURCE="$SCRIPT_DIR/game-screenshot-studio"
COMMAND_SOURCE="$SCRIPT_DIR/commands/game-screenshot.md"
SCOPE="project"
PROJECT_PATH="$PWD"
FORCE=0
INSTALL_TOOLS=0
INSTALL_BROWSER=0
ADD_MCP=0
LINK=0

while [[ $# -gt 0 ]]; do
  case "$1" in
    --global) SCOPE="global"; shift ;;
    --project) SCOPE="project"; if [[ $# -gt 1 && "$2" != --* ]]; then PROJECT_PATH="$2"; shift 2; else shift; fi ;;
    --force) FORCE=1; shift ;;
    --link) LINK=1; shift ;;
    --install-tools) INSTALL_TOOLS=1; shift ;;
    --install-browser) INSTALL_BROWSER=1; shift ;;
    --add-playwright-mcp) ADD_MCP=1; shift ;;
    --help) echo "Usage: ./install.sh [--global | --project [PATH]] [--force] [--link] [--install-tools] [--install-browser] [--add-playwright-mcp]"; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

[[ -f "$SOURCE/SKILL.md" ]] || { echo "Kit payload missing: $SOURCE" >&2; exit 1; }
[[ -f "$COMMAND_SOURCE" ]] || { echo "Kit payload missing: $COMMAND_SOURCE" >&2; exit 1; }

if [[ "$SCOPE" == "global" ]]; then
  ROOT="$HOME/.config/opencode/skills"
  CMD_ROOT="$HOME/.config/opencode/commands"
  CONFIG_CANDIDATES=("$HOME/.config/opencode/opencode.json" "$HOME/.config/opencode/opencode.jsonc")
  DEFAULT_CONFIG="$HOME/.config/opencode/opencode.json"
else
  [[ -d "$PROJECT_PATH" ]] || { echo "Project path does not exist: $PROJECT_PATH" >&2; exit 1; }
  PROJECT_ROOT="$(cd -- "$PROJECT_PATH" && pwd)"
  ROOT="$PROJECT_ROOT/.opencode/skills"
  CMD_ROOT="$PROJECT_ROOT/.opencode/commands"
  CONFIG_CANDIDATES=("$PROJECT_ROOT/opencode.json" "$PROJECT_ROOT/opencode.jsonc" "$PROJECT_ROOT/.opencode/opencode.json" "$PROJECT_ROOT/.opencode/opencode.jsonc")
  DEFAULT_CONFIG="$PROJECT_ROOT/opencode.json"
fi
DEST="$ROOT/game-screenshot-studio"
CMD_DEST="$CMD_ROOT/game-screenshot.md"
TOOLS_DIR="$SOURCE/tools"
if [[ "$LINK" -eq 0 ]]; then TOOLS_DIR="$DEST/tools"; fi

resolve_config() {
  CONFIG=""
  local candidate
  for candidate in "${CONFIG_CANDIDATES[@]}"; do
    if [[ -f "$candidate" ]]; then CONFIG="$candidate"; break; fi
  done
}

json_config_or_hint() {
  # $1 = python script text (fed to python on stdin); $2/$3 = extra script arguments.
  local script="$1"
  if ! command -v python3 >/dev/null 2>&1; then
    echo "python3 is required to edit OpenCode config. Install it or edit the config manually: $CONFIG" >&2
    return 1
  fi
  local rc=0
  python3 - "$CONFIG" "${2:-}" "${3:-}" <<<"$script" || rc=$?
  if [[ "$rc" -eq 2 ]]; then
    echo "Config is not plain JSON (JSONC or comments); it was left untouched: $CONFIG"
    echo "Merge manually using: ${3:-your preferred snippet}"
    return 0
  fi
  return "$rc"
}

# --- Skill install (copy mode) or skill-source registration (link mode) ---
if [[ "$LINK" -eq 1 ]]; then
  if [[ -e "$DEST" ]]; then
    echo "Note: a copied skill already exists at $DEST. The linked source takes precedence by default; delete that folder manually if you want only the linked copy."
  fi
  resolve_config
  if [[ -z "$CONFIG" ]]; then
    mkdir -p "$(dirname "$DEFAULT_CONFIG")"
    cat > "$DEFAULT_CONFIG" <<JSON
{
  "\$schema": "https://opencode.ai/config.json",
  "skills": [
    "$SCRIPT_DIR"
  ]
}
JSON
    echo "Created OpenCode config with linked skill source: $DEFAULT_CONFIG"
  elif [[ "$CONFIG" == *.json ]]; then
    cp "$CONFIG" "$CONFIG.backup-$(date +%Y%m%d-%H%M%S)"
    json_config_or_hint "$(cat <<'PY'
import json, sys
from pathlib import Path
p = Path(sys.argv[1])
kit = sys.argv[2]
try:
    data = json.loads(p.read_text(encoding='utf-8'))
except json.JSONDecodeError:
    sys.exit(2)
skills = data.setdefault('skills', [])
if kit in skills:
    print(f'Skill source already registered; left unchanged: {p}')
else:
    skills.append(kit)
    p.write_text(json.dumps(data, indent=2) + '\n', encoding='utf-8')
    print(f'Registered skill source in: {p}')
PY
)" "$SCRIPT_DIR" "$SOURCE/references/opencode-integration.md" || exit 1
  else
    echo "Found JSONC config; did not alter it. Add this entry to the \"skills\" array in $CONFIG:"
    echo "  \"$SCRIPT_DIR\""
    echo "See $SOURCE/references/opencode-integration.md for details."
  fi
  echo "Linked Game Screenshot Studio skill source: $SCRIPT_DIR"
else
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
fi

# --- Slash command install ---
if [[ -e "$CMD_DEST" ]]; then
  if [[ "$FORCE" -eq 1 ]]; then
    mv "$CMD_DEST" "$CMD_DEST.backup-$(date +%Y%m%d-%H%M%S)"
    cp "$COMMAND_SOURCE" "$CMD_DEST"
    echo "Replaced command at: $CMD_DEST"
  else
    echo "Command already exists at $CMD_DEST; left unchanged (use --force to replace)."
  fi
else
  mkdir -p "$CMD_ROOT"
  cp "$COMMAND_SOURCE" "$CMD_DEST"
  echo "Installed /game-screenshot command to: $CMD_DEST"
fi

# --- Optional Playwright MCP configuration ---
if [[ "$ADD_MCP" -eq 1 ]]; then
  resolve_config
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
    json_config_or_hint "$(cat <<'PY'
import json, sys
from pathlib import Path
p = Path(sys.argv[1])
try:
    data = json.loads(p.read_text(encoding='utf-8'))
except json.JSONDecodeError:
    sys.exit(2)
mcp = data.setdefault('mcp', {})
servers = mcp.setdefault('servers', {})
if 'playwright' in servers:
    print(f'A Playwright MCP server already exists; left unchanged: {p}')
else:
    servers['playwright'] = {
        'type': 'local',
        'command': ['npx', '-y', '@playwright/mcp@latest'],
        'timeout': {'startup': 45000, 'catalog': 30000, 'execution': 120000}
    }
    p.write_text(json.dumps(data, indent=2) + '\n', encoding='utf-8')
    print(f'Added Playwright MCP to: {p}')
PY
)" "" "$SOURCE/references/playwright-mcp.jsonc" || exit 1
  else
    echo "Found JSONC config; did not alter it. Merge the snippet from: $SOURCE/references/playwright-mcp.jsonc"
    echo "Or run: opencode mcp add playwright -- npx -y @playwright/mcp@latest"
  fi
fi

# --- Optional helper dependencies and browser ---
if [[ "$INSTALL_TOOLS" -eq 1 || "$INSTALL_BROWSER" -eq 1 ]]; then
  command -v npm >/dev/null 2>&1 || { echo 'Install Node.js 20+ first.' >&2; exit 1; }
  (cd "$TOOLS_DIR" && npm install)
  if [[ "$INSTALL_BROWSER" -eq 1 ]]; then (cd "$TOOLS_DIR" && npx playwright install chromium); fi
fi

echo
echo 'Next:'
echo '  1. Run /reload in OpenCode (skills, commands, and MCP config hot-reload; no restart needed).'
echo '  2. Run /mcps and confirm Playwright is connected if MCP was configured.'
echo '  3. In a game project, run: /game-screenshot inspect this game and prepare a capture plan.'
