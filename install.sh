#!/usr/bin/env bash
# Installs banan2114's VS Code setup on macOS / Linux.
#
#   curl -fsSL https://raw.githubusercontent.com/banan2114/vscode/main/install.sh | bash
#   curl -fsSL .../install.sh | bash -s -- --minimal
#   ./install.sh --sections core,tools,lua --editor codium
#
# Options:
#   --sections a,b   sections from extensions.txt; "all" = everything,
#                    including "personal" (core is always included)
#   --minimal        core only (theme, icons, blur)
#   --editor NAME    code | code-insiders | codium | cursor   (default: code)
#   --install-font   install Cascadia Code via brew (macOS)
#   --skip-extensions, --skip-settings, --dry-run

set -euo pipefail

# ---------------------------------------------------------------- config ---
REPO="banan2114/vscode"   # <-- your GitHub "user/repo"
BRANCH="main"
CSS_DIR="$HOME/.vscode"
# --------------------------------------------------------------------------

RAW_BASE="https://raw.githubusercontent.com/$REPO/$BRANCH"
SCRIPT_DIR=""
if [ -n "${BASH_SOURCE[0]:-}" ] && [ -f "${BASH_SOURCE[0]}" ]; then
  SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
fi

SECTIONS=""; MINIMAL=0; EDITOR_NAME="code"; SKIP_EXT=0; SKIP_SET=0; DRY=0; FONT=0
while [ $# -gt 0 ]; do
  case "$1" in
    --sections) SECTIONS="$2"; shift 2 ;;
    --minimal) MINIMAL=1; shift ;;
    --editor) EDITOR_NAME="$2"; shift 2 ;;
    --skip-extensions) SKIP_EXT=1; shift ;;
    --skip-settings) SKIP_SET=1; shift ;;
    --dry-run) DRY=1; shift ;;
    --install-font) FONT=1; shift ;;
    -h|--help) sed -n '2,14p' "$0" 2>/dev/null || true; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

c_step=$'\033[36m'; c_ok=$'\033[32m'; c_skip=$'\033[90m'; c_warn=$'\033[33m'; c_off=$'\033[0m'
step() { printf '\n%s==> %s%s\n' "$c_step" "$1" "$c_off"; }
ok()   { printf '  %s[ok]%s %s\n' "$c_ok" "$c_off" "$1"; }
skip() { printf '  %s[--] %s%s\n' "$c_skip" "$1" "$c_off"; }
warn() { printf '  %s[!]%s  %s\n' "$c_warn" "$c_off" "$1"; }

repo_file() {
  if [ -n "$SCRIPT_DIR" ] && [ -f "$SCRIPT_DIR/$1" ]; then cat "$SCRIPT_DIR/$1"
  else curl -fsSL "$RAW_BASE/$1"; fi
}

# --- editor ---
case "$EDITOR_NAME" in
  code)          APP_DIR="Code";            CLI="code";          MAC_APP="Visual Studio Code" ;;
  code-insiders) APP_DIR="Code - Insiders"; CLI="code-insiders"; MAC_APP="Visual Studio Code - Insiders" ;;
  codium)        APP_DIR="VSCodium";        CLI="codium";        MAC_APP="VSCodium" ;;
  cursor)        APP_DIR="Cursor";          CLI="cursor";        MAC_APP="Cursor" ;;
  *) echo "Unknown editor: $EDITOR_NAME" >&2; exit 1 ;;
esac

if [ "$(uname)" = "Darwin" ]; then
  USER_DIR="$HOME/Library/Application Support/$APP_DIR/User"
  command -v "$CLI" >/dev/null 2>&1 || CLI="/Applications/$MAC_APP.app/Contents/Resources/app/bin/$CLI"
else
  USER_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/$APP_DIR/User"
fi

printf '\033[35mVS Code setup by @banan2114\033[0m\n'
[ "$DRY" = 1 ] && warn "Dry run: nothing will be changed"

if ! command -v "$CLI" >/dev/null 2>&1 && [ ! -x "$CLI" ]; then
  echo "'$EDITOR_NAME' CLI not found. In the editor run: Shell Command: Install '$EDITOR_NAME' command in PATH" >&2
  exit 1
fi
ok "Editor: $CLI"

# --- extensions ---
if [ "$SKIP_EXT" = 0 ]; then
  step "Extensions"
  LIST="$(repo_file extensions.txt)"
  ALL_SECTIONS="$(printf '%s\n' "$LIST" | sed -nE 's/^#[[:space:]]*\[([A-Za-z0-9_-]+)\].*/\1/p' | tr 'A-Z' 'a-z')"

  if [ "$MINIMAL" = 1 ]; then WANTED="core"
  elif [ "$(printf '%s' "$SECTIONS" | tr 'A-Z' 'a-z' | tr -d ' ')" = "all" ]; then WANTED="$ALL_SECTIONS"
  elif [ -n "$SECTIONS" ]; then WANTED="core $(printf '%s' "$SECTIONS" | tr ',' ' ' | tr 'A-Z' 'a-z')"
  else WANTED="$(printf '%s\n' "$ALL_SECTIONS" | grep -vx personal)"; fi
  WANTED="$(printf '%s\n' $WANTED | awk '!seen[$0]++')"

  INSTALLED="$("$CLI" --list-extensions 2>/dev/null | tr 'A-Z' 'a-z' || true)"
  FAILED=""

  for s in $WANTED; do
    if ! printf '%s\n' "$ALL_SECTIONS" | grep -qx "$s"; then
      warn "Unknown section '$s'. Available: $(printf '%s ' $ALL_SECTIONS)"; continue
    fi
    printf '  \033[36m[%s]\033[0m\n' "$s"
    ids="$(printf '%s\n' "$LIST" | awk -v want="$s" '
      /^#[[:space:]]*\[/ { match($0, /\[[A-Za-z0-9_-]+\]/); cur = tolower(substr($0, RSTART+1, RLENGTH-2)); next }
      /^[[:space:]]*(#|$)/ { next }
      { gsub(/[[:space:]\r]/, ""); if (cur == want) print tolower($0) }')"
    for id in $ids; do
      if printf '%s\n' "$INSTALLED" | grep -qx "$id"; then skip "$id (already installed)"; continue; fi
      if [ "$DRY" = 1 ]; then ok "$id (would install)"; continue; fi
      if "$CLI" --install-extension "$id" >/dev/null 2>&1; then ok "$id"; else warn "$id - install failed"; FAILED="$FAILED $id"; fi
    done
  done
  [ -n "$FAILED" ] && warn "Failed:$FAILED. Try installing them manually."
fi

# --- settings + css ---
if [ "$SKIP_SET" = 0 ]; then
  step "Settings"
  CSS_PATH="$CSS_DIR/vibrancy.css"
  SETTINGS_PATH="$USER_DIR/settings.json"
  if [ "$DRY" = 1 ]; then
    ok "would write $CSS_PATH"
    ok "would back up and replace $SETTINGS_PATH"
  else
    mkdir -p "$CSS_DIR" "$USER_DIR"
    repo_file vibrancy.css > "$CSS_PATH"
    ok "vibrancy.css -> $CSS_PATH"
    if [ -f "$SETTINGS_PATH" ]; then
      BACKUP="$USER_DIR/settings.backup-$(date +%Y%m%d-%H%M%S).json"
      cp "$SETTINGS_PATH" "$BACKUP"
      ok "backup -> $BACKUP"
    fi
    # Windows-only blur types -> "auto" on macOS/Linux
    repo_file settings.json \
      | sed -e "s|{{VIBRANCY_CSS}}|$CSS_PATH|" \
            -E -e 's/("vscode_vibrancy\.type":[[:space:]]*)"[^"]*"/\1"auto"/' \
      > "$SETTINGS_PATH"
    ok "settings.json -> $SETTINGS_PATH"
  fi
fi

# --- font ---
step "Font"
if command -v fc-list >/dev/null 2>&1 && fc-list | grep -qi "Cascadia Code"; then ok "Cascadia Code is installed"
elif [ "$(uname)" = "Darwin" ] && ls "$HOME/Library/Fonts" /Library/Fonts 2>/dev/null | grep -qi cascadia; then ok "Cascadia Code is installed"
elif [ "$FONT" = 1 ]; then
  if [ "$(uname)" = "Darwin" ]; then
    if command -v brew >/dev/null 2>&1; then
      if [ "$DRY" = 1 ]; then ok "would run: brew install --cask font-cascadia-code"
      elif brew install --cask font-cascadia-code >/dev/null 2>&1; then ok "Cascadia Code installed"
      else warn "brew install failed - download the font manually"; fi
    else warn "Homebrew not found. Install it from https://brew.sh, then re-run with --install-font"; fi
  elif [ "$DRY" = 1 ]; then
    ok "Cascadia Code not found; --install-font has no package for this OS - see the release page"
  else
    warn "Cascadia Code not found; --install-font has no package for this OS"
    warn "Download: https://github.com/microsoft/cascadia-code/releases"
  fi
else
  warn "Cascadia Code not found: https://github.com/microsoft/cascadia-code/releases"
  [ "$(uname)" = "Darwin" ] && warn "or: brew install --cask font-cascadia-code (or run with --install-font)"
fi

step "Almost done - enable the blur manually:"
cat <<'EOF'
  1. Open VS Code.
  2. Cmd/Ctrl+Shift+P -> "Enable Vibrancy" (may ask for your password).
  3. Fully quit VS Code and open it again.

  After every VS Code update: "Reload Vibrancy".
  To roll back: "Disable Vibrancy" first, then restore settings.backup-*.json.
EOF
