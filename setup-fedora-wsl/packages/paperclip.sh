#!/usr/bin/env bash
# Paperclip — agent orchestration for Claude Code and Codex, served on
# http://localhost:3100 (loopback, local_trusted, telemetry off).
#
# Installed with Paperclip's own managed installer, not mise: mise's npm backend
# skips postinstall scripts, which leaves the embedded PostgreSQL without its
# shared-library symlinks. Runs as a *system* unit with User=$USER because the
# per-user systemd manager (user@UID.service) fails to start on this WSL.
# The unit is installed but not enabled: Paperclip starts on demand
# (`sudo systemctl start paperclip`), never at boot. This step starts it for
# its own setup and leaves it running.
# Ends by running paperclip/configure.sh, which imports the Keystone agent team.
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
source "$SCRIPT_DIR/lib/utils.sh"

assert_not_root
assert_dnf

PAPERCLIP_VERSION="2026.1202.0"
SHIM="$HOME/.local/bin/paperclipai"
CONFIG="$HOME/.paperclip/instances/default/config.json"
HEALTH_URL="http://127.0.0.1:3100/api/health"
UI_URL="http://localhost:3100"
BOARD_KEY_FILE="${PAPERCLIP_BOARD_API_KEY_FILE:-$HOME/.config/paperclip/board-api-key}"
UNIT_DIR="${SYSTEMD_UNIT_DIR:-/etc/systemd/system}"
HEALTH_TIMEOUT="${PAPERCLIP_HEALTH_TIMEOUT:-120}"
CONFIGURE="${PAPERCLIP_CONFIGURE:-$SCRIPT_DIR/../paperclip/configure.sh}"

export PATH="$HOME/.local/bin:$HOME/.local/share/mise/shims:$PATH"

if ! is_installed node; then
    log_error "node not found — run --mise first (node is a mise-managed tool)"
    exit 1
fi

# Shared libraries for the headless Chromium that agents' mermaid-cli renders with.
dnf_install nss nspr nss-util atk at-spi2-atk at-spi2-core alsa-lib mesa-libgbm \
    libXcomposite libXdamage libXfixes libXrandr

shim_node() {
    sed -n "s/^exec '\([^']*\)'.*/\1/p" "$SHIM"
}

needs_install() {
    [[ -x "$SHIM" ]] || return 0
    [[ -e "$(shim_node)" ]] || return 0
    [[ "$("$SHIM" --version 2>/dev/null | awk '{print $1}')" == "$PAPERCLIP_VERSION" ]] || return 0
    return 1
}

health_code() {
    curl -s -o /dev/null -w '%{http_code}' "$HEALTH_URL" || true
}

restart_needed=false

log_step "Paperclip $PAPERCLIP_VERSION"
if needs_install; then
    restart_needed=true
    npx -y "paperclipai@$PAPERCLIP_VERSION" install --version "$PAPERCLIP_VERSION" --yes
    log_success "Paperclip $PAPERCLIP_VERSION installed: $SHIM"
else
    log_skip "Paperclip $PAPERCLIP_VERSION"
fi

log_step "Paperclip instance"
if [[ -f "$CONFIG" ]]; then
    log_skip "Paperclip instance ($CONFIG)"
else
    PAPERCLIP_TELEMETRY_DISABLED=1 setsid "$SHIM" onboard --yes --no-install-service </dev/null >/dev/null 2>&1 &
    onboard_pid=$!
    for _ in $(seq 1 "$HEALTH_TIMEOUT"); do
        [[ -f "$CONFIG" && "$(health_code)" == "200" ]] && break
        sleep 1
    done
    kill -- "-$onboard_pid" 2>/dev/null || true
    wait "$onboard_pid" 2>/dev/null || true
    for _ in $(seq 1 30); do
        pgrep -g "$onboard_pid" >/dev/null 2>&1 || break
        sleep 1
    done
    if [[ ! -f "$CONFIG" ]]; then
        log_error "Onboarding did not write $CONFIG"
        exit 1
    fi
    log_success "Instance onboarded (local_trusted, loopback)"
fi

# authenticated (login required), still loopback-only. From 2026.1202.0, local_trusted gives
# implicit board access only to requests it can trace to one of $USER's processes, and the
# Windows browser arrives through WSL's localhost relay, which no process in this distro owns:
# every page answers "Board access required". A login works from both sides of WSL.
# Sign-up stays open only until the board is claimed: a saved board key means it has been.
claimed=false
[[ -n "${PAPERCLIP_BOARD_API_KEY:-}" || -s "$BOARD_KEY_FILE" ]] && claimed=true
config_before="$(cat "$CONFIG")"
node -e '
    const fs = require("fs");
    const [path, claimed] = process.argv.slice(1);
    const config = JSON.parse(fs.readFileSync(path, "utf8"));
    config.telemetry = { ...config.telemetry, enabled: false };
    config.server = {
        ...config.server,
        deploymentMode: "authenticated",
        exposure: "private",
        bind: "loopback",
        allowedHostnames: [...new Set([...(config.server.allowedHostnames ?? []), "localhost", "127.0.0.1"])],
    };
    if (claimed === "true") config.auth = { ...config.auth, disableSignUp: true };
    fs.writeFileSync(path, JSON.stringify(config, null, 2) + "\n");
' "$CONFIG" "$claimed"
[[ "$(cat "$CONFIG")" == "$config_before" ]] || restart_needed=true
log_success "Telemetry disabled, authenticated loopback mode set in $CONFIG"

log_step "Paperclip system service"
unit="$(sed -e "s|@USER@|$USER|g" -e "s|@HOME@|$HOME|g" "$SCRIPT_DIR/systemd/paperclip.service")"
if [[ "$unit" != "$(cat "$UNIT_DIR/paperclip.service" 2>/dev/null)" ]]; then
    printf '%s\n' "$unit" | sudo tee "$UNIT_DIR/paperclip.service" >/dev/null
    restart_needed=true
fi
sudo systemctl daemon-reload
# Earlier versions enabled it at boot; on-demand now.
if systemctl is-enabled --quiet paperclip.service 2>/dev/null; then
    sudo systemctl disable paperclip.service >/dev/null 2>&1
    log_success "paperclip.service no longer starts at boot"
fi
if systemctl is-active --quiet paperclip.service && $restart_needed; then
    sudo systemctl restart paperclip.service
    log_info "paperclip.service restarted to pick up the new install or unit"
else
    sudo systemctl start paperclip.service
fi
log_success "paperclip.service installed, on demand ($UNIT_DIR/paperclip.service)"

log_step "Keystone agent team"
for _ in $(seq 1 "$HEALTH_TIMEOUT"); do
    [[ "$(health_code)" == "200" ]] && break
    sleep 1
done
if [[ "$(health_code)" != "200" ]]; then
    log_error "Paperclip is not healthy at $HEALTH_URL — check 'sudo systemctl status paperclip'"
    exit 1
fi
# configure.sh calls the board API with a named, non-expiring board key kept in a 0600 file.
# Creating it needs one browser approval from the signed-in instance admin.
if [[ -z "${PAPERCLIP_BOARD_API_KEY:-}" && ! -s "$BOARD_KEY_FILE" ]]; then
    log_info "No board API key yet ($BOARD_KEY_FILE)"
    log_info "  New instance? Open $UI_URL, create your account, then open the board-claim URL from:"
    log_info "    sudo journalctl -u paperclip | grep board-claim"
    log_info "  Then approve the CLI request below in the same browser."
    "$SHIM" auth login --api-base "$UI_URL" --no-browser
    mkdir -p "$(dirname "$BOARD_KEY_FILE")"
    ( umask 077
      "$SHIM" token board create --name keystone-configure --never-expires --api-base "$UI_URL" --json \
          | node -e 'let s = ""; process.stdin.on("data", (d) => s += d).on("end", () => {
                const token = JSON.parse(s).key?.token;
                if (!token) process.exit(1);
                process.stdout.write(token);
            })' > "$BOARD_KEY_FILE.tmp" )
    mv "$BOARD_KEY_FILE.tmp" "$BOARD_KEY_FILE"
    log_success "Board API key saved to $BOARD_KEY_FILE"
fi
PAPERCLIP_BOARD_API_KEY_FILE="$BOARD_KEY_FILE" bash "$CONFIGURE"
log_success "Keystone agent team configured"

if ! codex login status >/dev/null 2>&1; then
    log_warn "Codex is not logged in — run 'codex login' (ChatGPT account) before starting Codex agents"
fi

log_info "Paperclip UI: http://localhost:3100 (also from Windows)"
log_info "Paperclip does not start at boot: 'sudo systemctl start paperclip' / 'stop paperclip'"
log_success "paperclip.sh complete"
