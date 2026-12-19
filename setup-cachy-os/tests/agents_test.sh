#!/usr/bin/env bash
# Network-free test of packages/agents.sh: a mock mise "installs" the agent
# CLIs as shims, and old native installs are planted to check they are removed
# while the agents' settings stay.
set -euo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SETUP_DIR="$(cd "$TEST_DIR/.." && pwd)"
TEST_ROOT="$(mktemp -d)"
trap 'rm -rf "$TEST_ROOT"' EXIT

export HOME="$TEST_ROOT/home"
MOCK_BIN="$TEST_ROOT/bin"
SHIMS="$HOME/.local/share/mise/shims"
export MISE_LOG="$TEST_ROOT/mise.log"
mkdir -p "$HOME" "$MOCK_BIN"
export PATH="$MOCK_BIN:/usr/bin:/bin"

# Any network installer is a failure: everything must come from mise.
cat > "$MOCK_BIN/curl" <<'MOCK_CURL'
#!/usr/bin/env bash
echo "curl unexpectedly invoked: $*" >&2
exit 99
MOCK_CURL

cat > "$MOCK_BIN/mise" <<'MOCK_MISE'
#!/usr/bin/env bash
set -euo pipefail
[[ "${1:-}" == "install" ]] || { echo "unexpected mise invocation: $*" >&2; exit 98; }
shift
echo "install $*" >> "$MISE_LOG"
shims="$HOME/.local/share/mise/shims"
mkdir -p "$shims"
for tool in "$@"; do
    if [[ "$tool" == "herdr" ]]; then
        cat > "$shims/herdr" <<'HERDR'
#!/usr/bin/env bash
set -euo pipefail
case "${1:-}" in
    integration)
        [[ "${2:-}" == "install" ]]
        mkdir -p "$HOME/.cache/herdr-test/integrations"
        touch "$HOME/.cache/herdr-test/integrations/${3:?missing integration name}"
        ;;
    completion)
        [[ "${2:-}" == "fish" ]]
        printf '%s\n' 'complete -c herdr -f'
        ;;
    *)
        echo "unexpected herdr invocation: $*" >&2
        exit 97
        ;;
esac
HERDR
    else
        printf '#!/usr/bin/env bash\n' > "$shims/$tool"
    fi
    chmod +x "$shims/$tool"
done
MOCK_MISE
# pacman reports the packages listed in $PACMAN_INSTALLED; sudo records what it
# was asked to run instead of touching the real system.
export PACMAN_INSTALLED="$TEST_ROOT/pacman-installed"
export SUDO_LOG="$TEST_ROOT/sudo.log"
echo "openai-codex" > "$PACMAN_INSTALLED"
cat > "$MOCK_BIN/pacman" <<'MOCK_PACMAN'
#!/usr/bin/env bash
[[ "${1:-}" == "-Q" ]] || { echo "unexpected pacman invocation: $*" >&2; exit 96; }
grep -qx "${2:?}" "$PACMAN_INSTALLED"
MOCK_PACMAN
cat > "$MOCK_BIN/sudo" <<'MOCK_SUDO'
#!/usr/bin/env bash
echo "$*" >> "$SUDO_LOG"
if [[ "${1:-}" == "pacman" && "${2:-}" == "-Rns" ]]; then
    sed -i "/^${4:?}\$/d" "$PACMAN_INSTALLED"
fi
MOCK_SUDO
chmod +x "$MOCK_BIN/curl" "$MOCK_BIN/mise" "$MOCK_BIN/pacman" "$MOCK_BIN/sudo"

fail() {
    echo "FAIL: $*" >&2
    exit 1
}

assert_file()       { [[ -f "$1" ]] || fail "expected file: $1"; }
assert_executable() { [[ -x "$1" ]] || fail "expected executable: $1"; }
assert_absent()     { [[ ! -e "$1" && ! -L "$1" ]] || fail "expected removed: $1"; }

# ── Old native installs, plus settings that must survive ─────────────────────
mkdir -p "$HOME/.local/bin" "$HOME/.local/share/claude/versions" \
    "$HOME/.codex/packages/standalone/current/bin" "$HOME/.opencode/bin" \
    "$HOME/.config/opencode"
touch "$HOME/.local/share/claude/versions/2.1.0" \
    "$HOME/.codex/packages/standalone/current/bin/codex" \
    "$HOME/.opencode/bin/opencode" "$HOME/.local/bin/herdr" \
    "$HOME/.codex/auth.json" "$HOME/.config/opencode/opencode.jsonc"
ln -s "$HOME/.local/share/claude/versions/2.1.0" "$HOME/.local/bin/claude"
ln -s "$HOME/.codex/packages/standalone/current/bin/codex" "$HOME/.local/bin/codex"
touch "$HOME/.local/bin/unrelated-tool"

bash "$SETUP_DIR/packages/agents.sh"

for legacy in .local/bin/claude .local/share/claude .local/bin/codex \
              .codex/packages/standalone .local/bin/herdr .opencode; do
    assert_absent "$HOME/$legacy"
done
assert_file "$HOME/.codex/auth.json"
assert_file "$HOME/.config/opencode/opencode.jsonc"
assert_file "$HOME/.local/bin/unrelated-tool"

grep -qx "pacman -Rns --noconfirm openai-codex" "$SUDO_LOG" || fail "expected the openai-codex package to be removed"
[[ "$(grep -c . "$SUDO_LOG")" -eq 1 ]] || fail "expected only openai-codex removed, got: $(<"$SUDO_LOG")"

grep -qx "install claude codex opencode herdr" "$MISE_LOG" || fail "expected mise install of the four agents"
for command_name in claude codex opencode herdr; do
    assert_executable "$SHIMS/$command_name"
done

for integration_name in claude codex opencode; do
    assert_file "$HOME/.cache/herdr-test/integrations/$integration_name"
done

COMPLETION_FILE="$HOME/.config/fish/completions/herdr.fish"
assert_file "$COMPLETION_FILE"
[[ "$(<"$COMPLETION_FILE")" == "complete -c herdr -f" ]] || fail "unexpected Fish completion content"

# ── Re-runs are idempotent ────────────────────────────────────────────────────
bash "$SETUP_DIR/packages/agents.sh"
bash "$SETUP_DIR/install.sh" --agents

# ── A mise that installs nothing is an error, not a silent pass ──────────────
rm -rf "$SHIMS"
printf '#!/usr/bin/env bash\nexit 0\n' > "$MOCK_BIN/mise"
if bash "$SETUP_DIR/packages/agents.sh" >/dev/null 2>&1; then
    fail "agents.sh succeeded although no agent CLI was installed"
fi

printf '%s\n' "agents_test.sh: PASS"
