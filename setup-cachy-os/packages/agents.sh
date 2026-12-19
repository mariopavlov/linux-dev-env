#!/usr/bin/env bash
# Agentic development tools: Claude Code, Codex, OpenCode, and Herdr
#
# All four are mise tools, listed in dotfiles/dot_config/mise/config.toml with
# the other CLIs, so `mise up` updates them and every machine runs the same
# versions. This step makes sure they are installed, removes the copies the
# old native installers left behind, and sets up Herdr's agent integrations
# and Fish completion.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$SCRIPT_DIR/lib/utils.sh"

assert_not_root

AGENTS=(claude codex opencode herdr)

export PATH="$HOME/.local/share/mise/shims:$PATH"

if ! is_installed mise; then
    log_error "mise not found — run --mise first"
    exit 1
fi

# ── Old native installs ───────────────────────────────────────────────────────
# Earlier versions of this step ran each agent's own installer, which put the
# binaries in ~/.local/bin, ~/.local/share/claude, ~/.codex/packages and
# ~/.opencode. Left in place they shadow the mise copies in any shell that puts
# ~/.local/bin first, and OpenCode's installer only ever installs OpenCode 1.
# Only the programs go: settings, sign-ins and sessions in ~/.claude, ~/.codex,
# ~/.config/opencode and ~/.local/share/opencode stay.
LEGACY_PATHS=(
    "$HOME/.local/bin/claude"
    "$HOME/.local/share/claude"
    "$HOME/.local/bin/codex"
    "$HOME/.local/bin/codex-code-mode-host"
    "$HOME/.codex/packages/standalone"
    "$HOME/.local/bin/herdr"
    "$HOME/.opencode"
)

log_step "Old native agent installs"
removed_legacy=false
for legacy_path in "${LEGACY_PATHS[@]}"; do
    if [[ -e "$legacy_path" || -L "$legacy_path" ]]; then
        rm -rf "$legacy_path"
        log_info "Removed $legacy_path"
        removed_legacy=true
    fi
done
if $removed_legacy; then
    log_success "Old native installs removed"
else
    log_info "None found"
fi

# ── System-package copies ─────────────────────────────────────────────────────
# CachyOS and Arch package some of the agents too (openai-codex is in extra).
# A second copy in /usr/bin drifts from the mise version and answers whenever
# the mise shims are not first on PATH, so the mise copy is the only one kept.
# Only the program goes; settings in ~/.codex, ~/.claude and so on stay.
SYSTEM_AGENT_PACKAGES=(openai-codex claude-code opencode)

log_step "System-package agent installs"
removed_system=false
for package_name in "${SYSTEM_AGENT_PACKAGES[@]}"; do
    if pkg_installed "$package_name"; then
        sudo pacman -Rns --noconfirm "$package_name"
        log_info "Removed package $package_name (mise provides it)"
        removed_system=true
    fi
done
if $removed_system; then
    log_success "System-package agent copies removed"
else
    log_info "None found"
fi

# ── Agent CLIs ────────────────────────────────────────────────────────────────
# Installs the versions config.toml asks for; a no-op once --mise has run.
log_step "Agent CLIs (mise)"
mise install "${AGENTS[@]}"
hash -r

for agent_name in "${AGENTS[@]}"; do
    if ! is_installed "$agent_name"; then
        log_error "'$agent_name' is not on PATH after mise install — is it in ~/.config/mise/config.toml? Run --dotfiles, then this step again"
        exit 1
    fi
done
log_success "Agent CLIs installed: ${AGENTS[*]}"

# Herdr integrations require each agent's configuration directory to exist.
# Fresh CLI installs may not create these directories until their first launch.
mkdir -p \
    "$HOME/.claude" \
    "$HOME/.codex" \
    "$HOME/.config/opencode"

log_step "Herdr agent integrations"
for agent_name in claude codex opencode; do
    herdr integration install "$agent_name"
    log_success "Herdr integration: $agent_name"
done

log_step "Herdr Fish completion"
FISH_COMPLETION_DIR="$HOME/.config/fish/completions"
FISH_COMPLETION_FILE="$FISH_COMPLETION_DIR/herdr.fish"
COMPLETION_TMP="$(mktemp)"
mkdir -p "$FISH_COMPLETION_DIR"

if herdr completion fish > "$COMPLETION_TMP"; then
    install -m 0644 "$COMPLETION_TMP" "$FISH_COMPLETION_FILE"
    rm -f "$COMPLETION_TMP"
    log_success "Fish completion installed: $FISH_COMPLETION_FILE"
else
    rm -f "$COMPLETION_TMP"
    log_error "Failed to generate Herdr Fish completion"
    exit 1
fi

log_success "agents.sh complete"
