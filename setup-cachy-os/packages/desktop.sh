#!/usr/bin/env bash
# Desktop (Hyprland + Noctalia): our Hyprland overrides and the system-wide theme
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

# ── Hyprland: our overrides on top of CachyOS's config ────────────────────────
# CachyOS ships ~/.config/hypr/hyprland.lua plus config/*.lua from /etc/skel.
# Our changes live in separate files from the shared dotfiles (applied by
# --dotfiles), each loaded last by a require line so CachyOS's own files stay
# untouched and can still be compared with /etc/skel after an update.
HYPR_DIR="$HOME/.config/hypr"
HYPR_OVERRIDES=(workspace-binds)   # config/<name>.lua

log_step "Hyprland overrides"

if [[ ! -f "$HYPR_DIR/hyprland.lua" ]]; then
    log_skip "Hyprland overrides (no ~/.config/hypr/hyprland.lua — not the Lua-config Hyprland edition)"
else
    for override in "${HYPR_OVERRIDES[@]}"; do
        if [[ ! -f "$HYPR_DIR/config/$override.lua" ]]; then
            log_warn "config/$override.lua missing — run --dotfiles first, then --desktop again"
            continue
        fi
        if grep -qF "require(\"config.$override\")" "$HYPR_DIR/hyprland.lua"; then
            log_skip "Hyprland override: $override"
        else
            printf '\n-- linux-dev-env dotfiles\nrequire("config.%s")\n' "$override" >> "$HYPR_DIR/hyprland.lua"
            log_success "Hyprland override loaded: $override"
        fi
    done
    if is_installed hyprctl && hyprctl version &>/dev/null; then
        hyprctl reload >/dev/null
        errors="$(hyprctl configerrors 2>/dev/null | tr -d '[:space:]')"
        if [[ -n "$errors" ]]; then
            log_error "Hyprland reports config errors — run: hyprctl configerrors"
            exit 1
        fi
        log_success "Hyprland reloaded"
    fi
fi

log_step "Noctalia colour scheme"

if ! is_installed noctalia; then
    log_skip "Noctalia (not installed — not the CachyOS Hyprland edition)"
    log_success "desktop.sh complete"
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
