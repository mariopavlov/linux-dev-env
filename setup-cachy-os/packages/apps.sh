#!/usr/bin/env bash
# Desktop applications: Zed, Zeal, Spotify, Google Chrome, VS Code, JetBrains Toolbox, Claude Desktop, ChatGPT, Copilot CLI, Antigravity CLI, ai-usagebar
#
# The other agent CLIs (Claude Code, Codex, OpenCode, Herdr) live in agents.sh.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$SCRIPT_DIR/lib/utils.sh"

assert_not_root
assert_paru

# ── Zed ───────────────────────────────────────────────────────────────────────
log_step "Zed editor"

if is_installed zed; then
    log_skip "Zed ($(zed --version 2>/dev/null || echo 'already installed'))"
else
    paru_install zed
    log_success "Zed installed"
fi

# ── Zeal ──────────────────────────────────────────────────────────────────────
# Offline documentation browser, the Linux counterpart of Dash on macOS: it
# reads the same docsets. Download docsets in Zeal under Tools → Docsets.
log_step "Zeal"

if pkg_installed zeal; then
    log_skip "Zeal ($(pacman -Q zeal | awk '{print $2}'))"
else
    paru_install zeal
    log_success "Zeal installed — add docsets in Tools → Docsets"
fi

# ── Spotify ───────────────────────────────────────────────────────────────────
# spotify-launcher is in the official repos: it fetches Spotify's own signed
# client from their apt repository and keeps it updated on each launch, so no
# AUR repackaging. The first launch downloads the client; then sign in.
log_step "Spotify"

if pkg_installed spotify-launcher; then
    log_skip "Spotify ($(pacman -Q spotify-launcher | awk '{print $2}'))"
else
    paru_install spotify-launcher
    log_success "Spotify installed — the first launch downloads the client"
fi

# ── Google Chrome ─────────────────────────────────────────────────────────────
# Not in the Arch/CachyOS repos: the AUR's google-chrome repackages Google's
# official stable .deb, checked against its checksum. paru -Syu updates it.
log_step "Google Chrome"

if pkg_installed google-chrome; then
    log_skip "Google Chrome ($(pacman -Q google-chrome | awk '{print $2}'))"
else
    paru_install google-chrome
    log_success "Google Chrome installed"
fi

# ── VS Code ───────────────────────────────────────────────────────────────────
log_step "VS Code"

if is_installed code; then
    log_skip "VS Code ($(code --version 2>/dev/null | head -1))"
else
    paru_install visual-studio-code-bin
    log_success "VS Code installed"
fi

# ── VS Code Insiders ─────────────────────────────────────────────────────────
log_step "VS Code Insiders"

if is_installed code-insiders; then
    log_skip "VS Code Insiders ($(code-insiders --version 2>/dev/null | head -1))"
else
    paru_install visual-studio-code-insiders-bin
    log_success "VS Code Insiders installed"
fi

# ── JetBrains Toolbox ─────────────────────────────────────────────────────────
log_step "JetBrains Toolbox"

# jetbrains-toolbox installs to ~/.local/share/JetBrains/Toolbox/
TOOLBOX_BIN="$HOME/.local/share/JetBrains/Toolbox/bin/jetbrains-toolbox"
if [[ -x "$TOOLBOX_BIN" ]] || is_installed jetbrains-toolbox; then
    log_skip "JetBrains Toolbox"
else
    paru_install jetbrains-toolbox
    log_success "JetBrains Toolbox installed"
    log_info "Launch once to complete setup: jetbrains-toolbox"
fi

# ── Claude Desktop ────────────────────────────────────────────────────────────
# Packaged in the [cachyos] repo, so it updates with paru -Syu.
log_step "Claude Desktop"

if pkg_installed claude-desktop; then
    log_skip "Claude Desktop"
else
    paru_install claude-desktop
    log_success "Claude Desktop installed"
fi

# ── ChatGPT desktop ───────────────────────────────────────────────────────────
# Not in the Arch/CachyOS repos or the AUR. OpenAI's documented Arch install
# (https://learn.chatgpt.com/codex/linux/linux-app) is a script that adds the
# signed [openai-chatgpt] pacman repo — it checks the signing key's fingerprint
# itself — and installs chatgpt-bin. From then on paru -Syu updates it.
# The script does a full system upgrade and asks for confirmation.
log_step "ChatGPT desktop"

if pkg_installed chatgpt-bin; then
    log_skip "ChatGPT desktop"
else
    CHATGPT_TMP="$(mktemp -d)"
    curl --proto '=https' --tlsv1.2 -fL -o "$CHATGPT_TMP/install-arch.sh" \
        https://persistent.oaistatic.com/codex-app-prod/linux/install-arch.sh
    sudo bash "$CHATGPT_TMP/install-arch.sh"
    rm -rf "$CHATGPT_TMP"
    log_success "ChatGPT desktop installed (opt out: remove /etc/pacman.d/openai-chatgpt.conf and its Include line)"
fi

# ── GitHub Copilot CLI ────────────────────────────────────────────────────────
# Node comes from mise, whose prefix is user-owned — no sudo, which is also what
# fixes the EACCES failures the old `sudo npm install -g` produced here.
log_step "GitHub Copilot CLI"

export PATH="$HOME/.local/share/mise/shims:$PATH"

if is_installed copilot; then
    log_skip "Copilot CLI ($(copilot --version 2>/dev/null || echo 'already installed'))"
elif ! is_installed npm; then
    log_warn "npm not found — run --mise first, then re-run --apps for Copilot CLI"
else
    npm install -g @github/copilot
    log_success "Copilot CLI installed"
fi

# ── Antigravity CLI ───────────────────────────────────────────────────────────
# Google's agent CLI (`agy`). Packaged in the [cachyos] repo, so it updates with
# paru -Syu. Sign in once by running `agy`.
log_step "Antigravity CLI"

if is_installed agy; then
    log_skip "Antigravity CLI ($(agy --version 2>/dev/null | head -1 || echo 'already installed'))"
else
    paru_install cachyos/antigravity-cli
    log_success "Antigravity CLI installed — run 'agy' once to sign in"
fi

# ── ai-usagebar ───────────────────────────────────────────────────────────────
# CLI behind the Noctalia "AI Usage" plugin (SUPER + CTRL + X, enabled by
# --desktop). It reads plan limits for Claude, Codex, Copilot, … from the
# sign-ins those CLIs already keep; nothing to configure for them.
# -bin: the prebuilt release, so no Rust toolchain build.
log_step "ai-usagebar"

if is_installed ai-usagebar; then
    log_skip "ai-usagebar ($(ai-usagebar --version 2>/dev/null || echo 'already installed'))"
else
    paru_install ai-usagebar-bin
    log_success "ai-usagebar installed"
fi

# Providers: Claude and Codex are on by default and read the CLIs' own
# sign-ins. Antigravity is read through `agy`, so it is switched on only where
# that CLI is installed. Z.AI and OpenRouter are on by default too but need API
# keys we don't use, so they are switched off rather than listed as errors.
# Usage shows once each agent is signed in (claude, codex, agy).
if is_installed ai-usagebar; then
    agy_on=false
    is_installed agy && agy_on=true
    printf '{"schema_version":1,"vendors":{"antigravity":%s,"zai":false,"openrouter":false}}' "$agy_on" \
        | ai-usagebar settings apply >/dev/null
    log_success "ai-usagebar providers: Claude, Codex$([[ $agy_on == true ]] && echo ', Antigravity')"
fi

# Codex, Claude Code, OpenCode and Herdr are installed by packages/agents.sh
# as mise tools — run `bash install.sh --agents`.

log_success "apps.sh complete"
