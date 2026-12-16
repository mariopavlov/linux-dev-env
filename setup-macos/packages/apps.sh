#!/usr/bin/env bash
# Desktop applications: Zed, VS Code, Chrome, Notion, Todoist, Sunsama,
# Roam Research
#
# Raycast is deliberately absent: it is installed and kept up to date by hand.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$SCRIPT_DIR/lib/utils.sh"

assert_not_root
assert_macos
assert_brew

# ── Editors ───────────────────────────────────────────────────────────────────
log_step "Zed editor"
cask_install zed "Zed.app"

log_step "VS Code"
cask_install visual-studio-code "Visual Studio Code.app"

# ── Browser ───────────────────────────────────────────────────────────────────
# Chrome rather than Safari: Claude in Chrome needs it.
log_step "Google Chrome"
cask_install google-chrome "Google Chrome.app"

# ── Productivity ──────────────────────────────────────────────────────────────
log_step "Notion"
cask_install notion "Notion.app"

# The cask is todoist-app; plain `todoist` does not exist.
log_step "Todoist"
cask_install todoist-app "Todoist.app"

log_step "Sunsama"
cask_install sunsama "Sunsama.app"

# roam-research, not `roam` — that cask is an unrelated virtual-office app.
log_step "Roam Research"
cask_install roam-research "Roam Research.app"

log_success "apps.sh complete"
