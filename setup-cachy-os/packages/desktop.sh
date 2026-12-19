#!/usr/bin/env bash
# Desktop (Hyprland + Noctalia): the system-wide theme
#
# Noctalia is the desktop shell CachyOS's Hyprland edition ships (bar,
# launcher, notifications, lock screen). It owns the colour scheme and pushes
# it to Hyprland, GTK, Qt/KDE, kitty, Alacritty and btop through its templates.
# Everything it does not reach (Neovim, Ghostty, Herdr) is set to the same
# Catppuccin Mocha in the shared dotfiles.
#
# This is the start of the Hyprland setup; more lands here as it is worked out.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$SCRIPT_DIR/lib/utils.sh"

assert_not_root

NOCTALIA_SCHEME="Catppuccin"

log_step "Noctalia colour scheme"

if ! is_installed noctalia; then
    log_skip "Noctalia (not installed — not the CachyOS Hyprland edition)"
    exit 0
fi

# The scheme lives in Noctalia's settings, which only the running shell writes
# safely; `noctalia msg` talks to it. Outside a Hyprland session (e.g. over SSH
# or from a TTY) there is no running instance, so say how to finish instead.
if ! current="$(noctalia msg color-scheme-get 2>/dev/null)"; then
    log_warn "Noctalia is not running — log in to Hyprland and re-run: bash install.sh --desktop"
    exit 0
fi

if [[ "$current" == "builtin $NOCTALIA_SCHEME" ]]; then
    log_skip "Noctalia scheme: $NOCTALIA_SCHEME"
else
    noctalia msg color-scheme-set builtin "$NOCTALIA_SCHEME" >/dev/null
    log_success "Noctalia scheme: $NOCTALIA_SCHEME (was: $current)"
fi

noctalia msg theme-mode-set dark >/dev/null
log_success "Noctalia theme mode: dark (Catppuccin Mocha)"

log_success "desktop.sh complete"
