#!/usr/bin/env bash
# Local AI: Ollama and LM Studio
#
# Both are casks that update themselves, so `brew upgrade` leaves them alone.
# Ollama's cask also links the `ollama` CLI into Homebrew's bin, which gives
# agents an OpenAI-compatible API on localhost:11434; LM Studio runs MLX
# models.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$SCRIPT_DIR/lib/utils.sh"

assert_not_root
assert_macos
assert_brew

# The cask is ollama-app; the `ollama` formula is the CLI-only server.
log_step "Ollama"
cask_install ollama-app "Ollama.app"

# LM Studio ships for Apple Silicon only.
log_step "LM Studio"
if [[ "$(uname -m)" == "arm64" ]]; then
    cask_install lm-studio "LM Studio.app"
else
    log_warn "LM Studio needs Apple Silicon — skipped on $(uname -m)"
fi

log_success "ai.sh complete"
