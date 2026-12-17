#!/usr/bin/env bash
# Network-free test of the cask steps: --apps (packages/apps.sh) and --ai
# (packages/ai.sh). A mock brew records every call instead of installing.
set -euo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SETUP_DIR="$(cd "$TEST_DIR/.." && pwd)"
TEST_ROOT="$(mktemp -d)"
trap 'rm -rf "$TEST_ROOT"' EXIT

export HOME="$TEST_ROOT/home"
MOCK_BIN="$TEST_ROOT/bin"
BREW_LOG="$TEST_ROOT/brew.log"
mkdir -p "$HOME" "$MOCK_BIN"
export PATH="$MOCK_BIN:/usr/bin:/bin"
export BREW_LOG

cat > "$MOCK_BIN/brew" <<'MOCK_BREW'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$*" >> "$BREW_LOG"
MOCK_BREW
chmod +x "$MOCK_BIN/brew"

# Lets the test pick the architecture LM Studio's check sees.
cat > "$MOCK_BIN/uname" <<'MOCK_UNAME'
#!/usr/bin/env bash
case "${1:-}" in
    -m) printf '%s\n' "${MOCK_ARCH:-arm64}" ;;
    *)  exec /usr/bin/uname "$@" ;;
esac
MOCK_UNAME
chmod +x "$MOCK_BIN/uname"

fail() {
    echo "FAIL: $*" >&2
    echo "--- brew calls ---" >&2
    cat "$BREW_LOG" >&2 2>/dev/null || true
    exit 1
}

installed_cask() {
    grep -qx "install --cask --quiet $1" "$BREW_LOG" 2>/dev/null
}

# cask_install skips anything already in /Applications, which the test cannot
# fake, so an app present on this Mac must be skipped rather than installed.
expect_cask() {
    local cask="$1" app="$2"
    if [[ -d "/Applications/$app" ]]; then
        ! installed_cask "$cask" || fail "$cask installed although /Applications/$app exists"
    else
        installed_cask "$cask" || fail "expected brew install --cask $cask"
    fi
}

expect_no_cask() {
    ! installed_cask "$1" || fail "did not expect brew install --cask $1"
}

reset_log() { : > "$BREW_LOG"; }

# ── --apps ────────────────────────────────────────────────────────────────────
reset_log
bash "$SETUP_DIR/packages/apps.sh"
expect_cask zed                "Zed.app"
expect_cask visual-studio-code "Visual Studio Code.app"
expect_cask google-chrome      "Google Chrome.app"
expect_cask notion             "Notion.app"
expect_cask todoist-app        "Todoist.app"
expect_cask sunsama            "Sunsama.app"
expect_cask roam-research      "Roam Research.app"
expect_no_cask jetbrains-toolbox

# ── --ai on Apple Silicon ─────────────────────────────────────────────────────
reset_log
MOCK_ARCH=arm64 bash "$SETUP_DIR/packages/ai.sh"
expect_cask ollama-app "Ollama.app"
expect_cask lm-studio  "LM Studio.app"

# ── --ai on Intel: no LM Studio ───────────────────────────────────────────────
reset_log
MOCK_ARCH=x86_64 bash "$SETUP_DIR/packages/ai.sh"
expect_cask ollama-app "Ollama.app"
expect_no_cask lm-studio

# ── Idempotency: apps in ~/Applications are skipped ───────────────────────────
mkdir -p "$HOME/Applications/Ollama.app" "$HOME/Applications/LM Studio.app"
reset_log
MOCK_ARCH=arm64 bash "$SETUP_DIR/packages/ai.sh"
expect_no_cask ollama-app
expect_no_cask lm-studio
rm -rf "$HOME/Applications"

# ── install.sh wiring ─────────────────────────────────────────────────────────
reset_log
MOCK_ARCH=arm64 bash "$SETUP_DIR/install.sh" --ai
expect_cask ollama-app "Ollama.app"
expect_cask lm-studio  "LM Studio.app"
expect_no_cask zed

grep -q -- '--ai' <<<"$(bash "$SETUP_DIR/install.sh" --help)" || fail "--ai missing from --help"

printf '%s\n' "casks_test.sh: PASS"
