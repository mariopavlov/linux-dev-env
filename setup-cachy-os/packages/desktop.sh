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
HYPR_OVERRIDES=(keybinds scratchpad)   # config/<name>.lua
# Overrides from earlier versions, now folded into keybinds.lua: their require
# lines are dropped so Hyprland does not load a stale copy.
HYPR_RETIRED=(workspace-binds plugin-binds)

log_step "Hyprland overrides"

if [[ ! -f "$HYPR_DIR/hyprland.lua" ]]; then
    log_skip "Hyprland overrides (no ~/.config/hypr/hyprland.lua — not the Lua-config Hyprland edition)"
else
    for retired in "${HYPR_RETIRED[@]}"; do
        if grep -qF "require(\"config.$retired\")" "$HYPR_DIR/hyprland.lua"; then
            sed -i "/require(\"config\.$retired\")/d" "$HYPR_DIR/hyprland.lua"
            rm -f "$HYPR_DIR/config/$retired.lua"
            log_success "Hyprland override retired: $retired (now in keybinds.lua)"
        fi
    done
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

# ── Text size ─────────────────────────────────────────────────────────────────
# One step bigger text at 100 % monitor scale. GTK apps (Firefox, GNOME apps)
# read it from GNOME's settings; the rest is in the dotfiles: Qt apps in
# qt6ct.conf (12 pt), Noctalia in config.toml (font_scale 1.10), kitty
# (font_size 12).
TEXT_SCALING="1.1"

log_step "Text size"
if is_installed gsettings; then
    gsettings set org.gnome.desktop.interface text-scaling-factor "$TEXT_SCALING"
    log_success "GTK text scaling: $TEXT_SCALING"
else
    log_skip "GTK text scaling (no gsettings)"
fi

# ── Noctalia plugins ──────────────────────────────────────────────────────────
# From Noctalia's community plugin source; config/keybinds.lua binds their
# panels to the same keys as Omarchy (SUPER + K, SUPER + CTRL + X).
#   kenn/keybind-cheatsheet  searchable list of the live Hyprland binds
#   felipeartur/ai-usagebar  Claude/Codex/… plan usage, read by the ai-usagebar
#                            CLI from the agents' own sign-ins (installed by apps.sh)
NOCTALIA_PLUGINS=(kenn/keybind-cheatsheet felipeartur/ai-usagebar)

log_step "Noctalia plugins"

plugin_list="$(noctalia msg plugins list 2>/dev/null || true)"
for plugin in "${NOCTALIA_PLUGINS[@]}"; do
    if grep -qE "^$plugin .* enabled" <<<"$plugin_list"; then
        log_skip "Noctalia plugin: $plugin"
    elif noctalia msg plugins enable "$plugin" >/dev/null; then
        log_success "Noctalia plugin enabled: $plugin"
    else
        log_warn "Could not enable Noctalia plugin $plugin — try: noctalia msg plugins enable $plugin"
    fi
done

# The cheatsheet keeps its list in a cache and rebuilds it only when asked, so
# keys added to keybinds.lua (reloaded above) would not show on SUPER + K.
if noctalia msg plugin kenn/keybind-cheatsheet:data all refresh >/dev/null 2>&1; then
    log_success "Keybind cheatsheet refreshed"
else
    log_warn "Could not refresh the keybind cheatsheet — try: noctalia msg plugin kenn/keybind-cheatsheet:data all refresh"
fi

log_success "desktop.sh complete"
