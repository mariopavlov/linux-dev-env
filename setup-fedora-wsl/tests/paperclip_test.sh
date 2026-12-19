#!/usr/bin/env bash
set -euo pipefail

TEST_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SETUP_DIR="$(cd "$TEST_DIR/.." && pwd)"
REAL_NODE_DIR="$(dirname "$(command -v node)")"
TEST_ROOT="$(mktemp -d)"
trap 'pkill -f "$TEST_ROOT" 2>/dev/null || true; rm -rf "$TEST_ROOT"' EXIT

export HOME="$TEST_ROOT/home"
export USER="tester"
export SYSTEMD_UNIT_DIR="$TEST_ROOT/etc/systemd/system"
export PAPERCLIP_HEALTH_TIMEOUT=10
export PAPERCLIP_CONFIGURE="$TEST_ROOT/configure.sh"
MOCK_BIN="$TEST_ROOT/bin"
LOG_DIR="$HOME/.cache/pc-test"
FAKE_NODE="$TEST_ROOT/node/bin/node"
mkdir -p "$HOME" "$MOCK_BIN" "$LOG_DIR" "$SYSTEMD_UNIT_DIR" "$(dirname "$FAKE_NODE")"
touch "$FAKE_NODE"
export PATH="$MOCK_BIN:$REAL_NODE_DIR:/usr/bin:/bin"
export LOG_DIR FAKE_NODE

cat > "$MOCK_BIN/npx" <<'MOCK'
#!/usr/bin/env bash
set -euo pipefail
echo "$*" >> "$LOG_DIR/npx.log"
mkdir -p "$HOME/.local/bin"
cat > "$HOME/.local/bin/paperclipai" <<'SHIM'
#!/usr/bin/env bash
echo "$*" >> "$LOG_DIR/paperclipai.log"
case "$1" in
    --version) echo "${MOCK_VERSION:-2026.1202.0} (managed npm pinned; payload $HOME/.paperclip/cli/installs/npm/x)" ;;
    onboard)
        mkdir -p "$HOME/.paperclip/instances/default"
        printf '{"server":{"port":3100},"telemetry":{"enabled":true}}\n' > "$HOME/.paperclip/instances/default/config.json"
        bash -c 'echo $$ > "$LOG_DIR/grandchild.pid"; exec sleep 300' &
        sleep 300 ;;
    token) echo '{"key":{"id":"k1","name":"keystone-configure","token":"pcb_test_token"}}' ;;
esac
exit 0
SHIM
printf "exec '%s' '/payload/index.js' \"\$@\"\n" "$FAKE_NODE" >> "$HOME/.local/bin/paperclipai"
chmod +x "$HOME/.local/bin/paperclipai"
MOCK

cat > "$MOCK_BIN/curl" <<'MOCK'
#!/usr/bin/env bash
if [[ -f "$HOME/.paperclip/instances/default/config.json" ]]; then printf 200; else printf 000; fi
MOCK

# dnf is logged rather than run: the real one needs root and the network.
cat > "$MOCK_BIN/sudo" <<'MOCK'
#!/usr/bin/env bash
if [[ "$1" == "dnf" ]]; then echo "$*" >> "$LOG_DIR/dnf.log"; exit 0; fi
"$@"
MOCK

# The unit runs (it was started by an earlier run) unless MOCK_UNIT_ACTIVE=0, a
# fresh machine. MOCK_UNIT_ENABLED=1 stands for an install from before
# Paperclip became on-demand, when it was enabled at boot.
cat > "$MOCK_BIN/systemctl" <<'MOCK'
#!/usr/bin/env bash
echo "$*" >> "$LOG_DIR/systemctl.log"
case "$1" in
    is-enabled) [[ "${MOCK_UNIT_ENABLED:-0}" == 1 ]] ;;
    is-active)  [[ "${MOCK_UNIT_ACTIVE:-1}" == 1 ]] ;;
esac
MOCK

cat > "$MOCK_BIN/codex" <<'MOCK'
#!/usr/bin/env bash
if [[ "${CODEX_LOGGED_IN:-0}" == "1" ]]; then echo "Logged in using ChatGPT" >&2; else echo "Not logged in" >&2; exit 1; fi
MOCK
chmod +x "$MOCK_BIN"/*

cat > "$PAPERCLIP_CONFIGURE" <<'MOCK'
#!/usr/bin/env bash
command -v paperclipai >/dev/null || { echo "paperclipai not on PATH" >&2; exit 1; }
echo configure >> "$LOG_DIR/configure.log"
MOCK

fail() { echo "FAIL: $*" >&2; exit 1; }
assert_contains() { grep -qF -- "$2" "$1" || fail "expected '$2' in $1"; }
count_lines() { local n; n="$(grep -cF -- "$2" "$1" 2>/dev/null)"; echo "${n:-0}"; }

UNIT="$SYSTEMD_UNIT_DIR/paperclip.service"
CONFIG="$HOME/.paperclip/instances/default/config.json"

export PAPERCLIP_BOARD_API_KEY=test-board-key
OUT="$(MOCK_UNIT_ACTIVE=0 bash "$SETUP_DIR/packages/paperclip.sh" 2>&1)"

assert_contains "$LOG_DIR/npx.log" "-y paperclipai@2026.1202.0 install --version 2026.1202.0 --yes"
assert_contains "$LOG_DIR/paperclipai.log" "onboard --yes --no-install-service"
[[ "$(node -e 'console.log(require(process.argv[1]).telemetry.enabled)' "$CONFIG")" == "false" ]] \
    || fail "telemetry not disabled in $CONFIG"
[[ "$(node -e 'const s = require(process.argv[1]).server; console.log(s.deploymentMode, s.exposure, s.bind, s.allowedHostnames.join(","))' "$CONFIG")" \
    == "authenticated private loopback localhost,127.0.0.1" ]] || fail "authenticated loopback mode not set in $CONFIG"

[[ -f "$UNIT" ]] || fail "unit not written: $UNIT"
assert_contains "$UNIT" "User=tester"
assert_contains "$UNIT" "ExecStart=$HOME/.local/bin/paperclipai run --instance default"
assert_contains "$UNIT" "Environment=PAPERCLIP_TELEMETRY_DISABLED=1"
assert_contains "$UNIT" "Environment=PATH=$HOME/.local/bin:$HOME/.opencode/bin:$HOME/.local/share/mise/shims:/usr/local/bin:/usr/bin:/bin"
assert_contains "$UNIT" "Restart=on-failure"
assert_contains "$LOG_DIR/systemctl.log" "daemon-reload"
grep -qxF "start paperclip.service" "$LOG_DIR/systemctl.log" || fail "a fresh install did not start paperclip.service"
grep -qE "^enable" "$LOG_DIR/systemctl.log" && fail "paperclip.service must not be enabled at boot"
[[ "$(count_lines "$LOG_DIR/configure.log" configure)" == 1 ]] || fail "configure.sh not run after install"

grep -qF "codex login" <<<"$OUT" || fail "expected a codex login warning"
OUT="$(CODEX_LOGGED_IN=1 bash "$SETUP_DIR/packages/paperclip.sh" 2>&1)"
grep -qF "codex login" <<<"$OUT" && fail "codex warning shown while logged in"

[[ "$(count_lines "$LOG_DIR/npx.log" install)" == 1 ]] || fail "reinstalled although up to date"
[[ "$(count_lines "$LOG_DIR/paperclipai.log" onboard)" == 1 ]] || fail "onboarded twice"
[[ "$(count_lines "$LOG_DIR/configure.log" configure)" == 2 ]] || fail "configure.sh not re-run on an up-to-date install"

rm "$FAKE_NODE"
bash "$SETUP_DIR/packages/paperclip.sh" >/dev/null 2>&1
[[ "$(count_lines "$LOG_DIR/npx.log" install)" == 2 ]] || fail "no reinstall after the shim's node disappeared"
touch "$FAKE_NODE"

: > "$LOG_DIR/systemctl.log"
: > "$LOG_DIR/configure.log"
MOCK_UNIT_ENABLED=1 bash "$SETUP_DIR/install.sh" --paperclip >/dev/null 2>&1
assert_contains "$LOG_DIR/systemctl.log" "disable paperclip.service"
assert_contains "$LOG_DIR/systemctl.log" "start paperclip.service"
grep -qE "^enable" "$LOG_DIR/systemctl.log" && fail "paperclip.service must not be enabled at boot"
assert_contains "$LOG_DIR/configure.log" "configure"

cat > "$PAPERCLIP_CONFIGURE" <<'MOCK'
#!/usr/bin/env bash
exit 1
MOCK
bash "$SETUP_DIR/packages/paperclip.sh" >/dev/null 2>&1 && fail "a failing configure.sh did not fail paperclip.sh"
cat > "$PAPERCLIP_CONFIGURE" <<'MOCK'
#!/usr/bin/env bash
echo configure >> "$LOG_DIR/configure.log"
MOCK

GRANDCHILD="$(cat "$LOG_DIR/grandchild.pid")"
kill -0 "$GRANDCHILD" 2>/dev/null && fail "onboarding left a process behind (pid $GRANDCHILD)"

: > "$LOG_DIR/systemctl.log"
CODEX_LOGGED_IN=1 bash "$SETUP_DIR/packages/paperclip.sh" >/dev/null 2>&1
grep -qF "restart paperclip.service" "$LOG_DIR/systemctl.log" && fail "restarted although nothing changed"

: > "$LOG_DIR/systemctl.log"
MOCK_VERSION=old CODEX_LOGGED_IN=1 bash "$SETUP_DIR/packages/paperclip.sh" >/dev/null 2>&1
assert_contains "$LOG_DIR/systemctl.log" "restart paperclip.service"

: > "$LOG_DIR/systemctl.log"
echo "# drift" >> "$UNIT"
CODEX_LOGGED_IN=1 bash "$SETUP_DIR/packages/paperclip.sh" >/dev/null 2>&1
assert_contains "$LOG_DIR/systemctl.log" "restart paperclip.service"

# An instance still in local_trusted is switched over and restarted.
: > "$LOG_DIR/systemctl.log"
node -e 'const fs = require("fs"); const c = JSON.parse(fs.readFileSync(process.argv[1])); c.server.deploymentMode = "local_trusted"; fs.writeFileSync(process.argv[1], JSON.stringify(c))' "$CONFIG"
CODEX_LOGGED_IN=1 bash "$SETUP_DIR/packages/paperclip.sh" >/dev/null 2>&1
assert_contains "$LOG_DIR/systemctl.log" "restart paperclip.service"

# Without a board API key, one is created after a browser login and kept in a 0600 file.
KEY_FILE="$HOME/.config/paperclip/board-api-key"
: > "$LOG_DIR/configure.log"
: > "$LOG_DIR/paperclipai.log"
env -u PAPERCLIP_BOARD_API_KEY CODEX_LOGGED_IN=1 bash "$SETUP_DIR/packages/paperclip.sh" >/dev/null 2>&1 \
    || fail "paperclip.sh failed without a board API key"
assert_contains "$LOG_DIR/paperclipai.log" "auth login --api-base http://localhost:3100 --no-browser"
assert_contains "$LOG_DIR/paperclipai.log" "token board create --name keystone-configure --never-expires"
[[ "$(<"$KEY_FILE")" == "pcb_test_token" ]] || fail "board API key not saved to $KEY_FILE"
[[ "$(stat -c %a "$KEY_FILE")" == "600" ]] || fail "$KEY_FILE is not mode 600"
[[ "$(count_lines "$LOG_DIR/configure.log" configure)" == 1 ]] || fail "configure.sh not run after creating a key"

env -u PAPERCLIP_BOARD_API_KEY CODEX_LOGGED_IN=1 bash "$SETUP_DIR/packages/paperclip.sh" >/dev/null 2>&1
[[ "$(count_lines "$LOG_DIR/paperclipai.log" "auth login")" == 1 ]] || fail "asked for a browser login although a key is saved"
[[ "$(node -e 'console.log(require(process.argv[1]).auth.disableSignUp)' "$CONFIG")" == "true" ]] \
    || fail "sign-up still open after the board was claimed"

printf '%s\n' "paperclip_test.sh: PASS"
