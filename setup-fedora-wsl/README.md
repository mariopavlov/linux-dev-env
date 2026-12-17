# Fedora on WSL — Post-Install Setup

Modular, idempotent post-install scripts for **Fedora running under WSL2**.

WSL variant of `../setup-fedora`: everything graphical lives on the Windows host, so this drops the
terminal emulator, fonts, GUI apps, gaming/GPU setup and Docker Engine and keeps the CLI
development environment.

> **No secrets in this repo.** SSH keys are managed by 1Password. Git credentials and tokens are
> injected at runtime via `op run` — never stored here.

---

## Prerequisites

- WSL2 with a Fedora distro (`wsl --install -d FedoraLinux-42` from Windows, or an imported rootfs)
- Windows Terminal for the terminal + font (install the Nerd Font on **Windows**, not in the distro)
- Docker Desktop for Windows if you want containers (see below)
- 1Password CLI (`op`) installed inside the distro if using secret injection (recommended)

---

## Quick Start

```bash
# Clone this repo (into the Linux filesystem, not /mnt/c — much faster)
git clone https://github.com/YOUR_USER/linux-dev-env.git ~/workspace/linux-dev-env
cd ~/workspace/linux-dev-env/setup-fedora-wsl

# Make scripts executable
chmod +x install.sh packages/*.sh

# Run everything at once
bash install.sh --all

# Or with 1Password secret injection (recommended)
op run --env-file=~/.op-env -- bash install.sh --all
```

---

## 1Password Secret Injection

Create `~/.op-env` (**not in this repo**) with references to your 1Password vault:

```bash
# ~/.op-env  (git-ignored, managed by 1Password)
GIT_USER_NAME=op://Private/Git/username
GIT_USER_EMAIL=op://Private/Git/email
```

Then run any script with:
```bash
op run --env-file=~/.op-env -- bash install.sh --base
```

For SSH keys: enable the **1Password SSH agent** in 1Password Settings → Developer, plus
**"Use the SSH agent with WSL"** under the same section on the Windows side.

### Optional Graphwise GitLab profile

This integration uses the Windows 1Password CLI to supply a PAT to Linux `glab`.
Install `op.exe` on Windows (`winget install 1password-cli`) and enable
**Settings → Developer → Integrate with 1Password CLI** in the Windows app.
The Linux `glab` must already be installed through mise.

Install the profile explicitly:

```bash
bash install.sh --glab-graphwise
```

Neither `--all`, `--dotfiles`, nor `--update` installs this integration. Run the
explicit flag again to update it and regenerate Fish completions at
`~/.config/fish/completions/glab.fish` (or under `$XDG_CONFIG_HOME`). Completion
generation and Tab completion bypass 1Password; commands and flags complete
without unlocking the vault. Suggestions that require API authentication may be
unavailable. Its source files live under `config/glab-graphwise/`,
outside the shared Chezmoi source.

Create `~/.config/glab-1password/graphwise.json` (or under `$XDG_CONFIG_HOME`):

```json
{
  "op_executable": "op.exe",
  "secret_reference": "op://VAULT_ID/ITEM_ID/FIELD_ID",
  "host": "gitlab.ontotext.com",
  "paths": ["~/workspace/gitlab.ontotext.com"]
}
```

Use **Copy Secret Reference** on your PAT field in 1Password. If `op.exe` is not
on WSL's PATH, set `op_executable` to its full `/mnt/c/.../op.exe` path. This
local file contains a reference, never the PAT; keep it outside the repository.
The installer preserves an existing profile and does not change saved GitLab credentials.

Start a new Fish session. Inside the configured workspace root, plain `glab`
automatically uses this profile. You can still select it explicitly from anywhere:

```fish
glab --graphwise auth status --hostname gitlab.ontotext.com
glab --graphwise mr list
```

`--graphwise` must be the first argument and is an alias for `--profile graphwise`.
To add another GitLab account, create a local `personal.json` alongside
`graphwise.json`, with its own host, secret reference, and `paths`. Select it with
`glab --profile personal mr list`, or work inside one of its configured roots.
GitHub repositories still use `gh`.

Paths must be absolute or start with `~/`. Matching includes nested directories
and worktrees, resolves symlinks, and uses the most specific root. Equal matches
across profiles require an explicit selection. Outside configured roots, the
normal CLI runs without a 1Password lookup. Omit `paths` to keep a profile manual.
An explicit `--repo`/`-R` or `--hostname` skips automatic selection; pair it with
`--graphwise` or `--profile NAME` when needed. Use `command glab` in Fish to bypass
the integration entirely. Profile selection supplies credentials; it does not
select a repository or change the current directory.

Bash and scripts can explicitly use `~/.local/bin/glab-1password mr list` for
Graphwise, or add `--auto` to use directory selection.
The token is supplied only to the child process; denied authorization or an
empty field stops the command without falling back to saved credentials.
After verifying access, clear any old plaintext token with
`command glab config set token '' --host gitlab.ontotext.com`.

---

## Usage

```
bash install.sh [flags]

Steps:
  --all        Run all steps (base → mise → langs → dotfiles → claude → agents → paperclip)
  --base       System layer: dnf packages, Fish + Fisher, Git config
  --mise       mise + every tool pinned in dotfiles/dot_config/mise/config.toml
  --langs      C/C++ toolchain, Rust (rustup), SDKMan, pynvim venv
  --dotfiles   Apply dotfiles via Chezmoi
  --claude     Symlink Claude Code config into ~/.claude/
  --agents     Install Claude Code, Codex, OpenCode, Herdr (from mise), and integrations
  --paperclip  Paperclip as a system service (localhost:3100) + the Keystone agent team
  --glab-graphwise  Optional 1Password profile (excluded from --all)

Maintenance:
  --update     Update everything installed (not part of --all)
  -h, --help   Show help
```

Flags are composable: `bash install.sh --base --mise --langs`

---

## The Two Layers

Tooling is split deliberately:

| Layer | Owner | What |
|-------|-------|------|
| **System** | `dnf` | Compilers and debuggers, Fish (it is the login shell, so it must be a real path in `/etc/shells`), git, curl, archive and system utilities |
| **Tools** | `mise` | node, go, java, bun, python, erlang, elixir, uv, neovim, and the CLI tools — bat, chezmoi, eza, fd, fzf, gh, glab, jq, k9s, kind, lazygit, ripgrep, starship, zoxide — and the agent CLIs: claude, codex, opencode, herdr |

Every mise-managed version lives in one file — [`dotfiles/dot_config/mise/config.toml`](../dotfiles/dot_config/mise/config.toml)
— which is **byte-identical across every distro in this repo**. That file is the unification point:
change a version there and it lands the same way on Ubuntu WSL, Fedora WSL, Fedora and CachyOS. No
apt/dnf/paru package-name differences, no per-distro GitHub-release tarball scripts, and no
`batcat`/`fdfind` naming shims.

```bash
mise ls        # what is managed, and where it came from
mise up        # upgrade everything
mise doctor    # diagnose PATH / activation problems
```

**PATH:** Fish gets `mise activate fish` from `config.fish`. Bash gets mise's *shims* via `~/.bashrc`,
which is what makes every toolchain visible to Neovim — `:!`, `:terminal`, and LSP/Mason spawns all
go through non-interactive bash, which never reads your Fish config. One line covers every managed
tool; only cargo needs its own, because rustup stays outside mise.

---

## What Gets Installed

### `--base` (packages/base.sh)

| Tool | Source | Notes |
|------|--------|-------|
| fish | `dnf` | Shell (set as login shell) |
| git / curl / gawk / zip / unzip / htop / btop | `dnf` | System utilities with no version pressure |
| util-linux-user | `dnf` | Provides `chsh`/`usermod` |
| Fisher + fzf.fish / bass / sponge | Fisher | Fish plugins. `nvm.fish` is gone — Node is mise's now |

`--base` also verifies the login shell actually took, and tells you which of the two usual causes
is at fault if it did not (a stale WSL session, or a Windows Terminal profile with a hardcoded
command line).

It also writes `/etc/binfmt.d/WSLInterop.conf`, so systemd re-registers WSL's handler for Windows
`.exe` files at every boot. Docker/QEMU multi-arch setups can wipe that handler, and git over SSH
(`ssh.exe` → 1Password) then fails with `ssh.exe: cannot execute binary file`. To restore it
mid-session: `echo ':WSLInterop:M::MZ::/init:PF' | sudo tee /proc/sys/fs/binfmt_misc/register`.

### `--mise` (packages/mise.sh)

Installs mise from the [official DNF repo](https://mise.jdx.dev/installing-mise.html) — not the curl
installer — so mise itself upgrades with `dnf upgrade` while it manages everything else. Then it
installs every tool in the shared manifest.

This also removes the COPR dependencies this tree used to carry: `atim/starship` and `atim/lazygit`
are no longer needed, since mise provides both.

| Managed | Tools |
|---------|-------|
| Runtimes | node (lts), go, bun, python, erlang, elixir (includes Mix and IEx), java (temurin-21) |
| Python tooling | uv |
| Editor | neovim, `npm:neovim` (the Node provider, pinned as a tool so it survives a Node version change) |
| CLI | bat, chezmoi, eza, fd, fzf, gh, glab, jq, k9s, kind, lazygit, ripgrep, starship, zoxide — and the agent CLIs: claude, codex, opencode, herdr |

> Chezmoi normally owns `~/.config/mise/config.toml`, but chezmoi is itself a mise-managed tool.
> `mise.sh` breaks the cycle by copying the repo's manifest into place first; the later `--dotfiles`
> step writes the identical file.

### `--langs` (packages/languages.sh)

Only what does *not* belong in mise:

| Kept out of mise | Why |
|------------------|-----|
| C/C++ toolchain | System compilers and debuggers; needs system integration |
| Rust (rustup) | Installed from `dnf` then `rustup-init`; mise's `rust` delegates to rustup anyway, and clippy / rustfmt / rust-analyzer are per-toolchain rustup components |
| SDKMan | Kept for kotlin, scala, maven, gradle, springboot. **The JDK itself comes from mise** |
| pynvim venv | `~/.nvim-venv` for Neovim's Python provider — uv's job |

Anaconda was **dropped**. It is a competing environment manager, and having it and mise both own
PATH invites confusing breakage. Use mise's python plus uv instead.

### `--update`

The gap the pre-mise setup had: eza, lazygit, starship, chezmoi, neovim and bun were installed once
and then never touched again, because every guard was a bare `is_installed` check. `--update` runs
`dnf upgrade` → `flatpak update` (when installed) → `mise up` → `rustup update` →
`fisher update` → `chezmoi apply`. Firmware is intentionally left to
the Windows host.

### `--dotfiles` (../dotfiles/)

Applied via Chezmoi from the shared `dotfiles/` directory. The Ghostty/Alacritty configs are applied but
unused under WSL — terminal appearance is a Windows Terminal setting.

### `--claude` (packages/claude.sh)

Symlinks everything in `claude-skills/dot-claude/` into `~/.claude/`.

### `--agents` (packages/agents.sh)

Installs the agentic terminal workflow. The four tools are mise tools, listed in the shared
[`config.toml`](../dotfiles/dot_config/mise/config.toml), so `mise up` updates them:

| Tool | Source | Notes |
|------|--------|-------|
| Claude Code | mise `claude` | Runs as `claude`; first launch prompts for authentication |
| OpenAI Codex CLI | mise `codex` | Runs as `codex`; first launch prompts for authentication. `bubblewrap` (dnf) is installed first for its command sandbox |
| OpenCode | mise `opencode` | OpenCode 2 (its own installer only ships OpenCode 1). Runs as `opencode`; configure a provider with `/connect` |
| Herdr | mise `herdr` | Persistent terminal workspaces for all three agents |

The step also installs the Herdr integrations for Claude Code, Codex, and OpenCode so their native
conversation sessions can be restored after a Herdr/WSL restart. Fish completion is generated at
`~/.config/fish/completions/herdr.fish`. Re-running `--agents` skips installed binaries and refreshes
the integrations and completion file.

The agents' own updaters are off (`DISABLE_AUTOUPDATER` in `config.fish`, `"update": "disable"` in
`opencode.jsonc`), so a second copy never appears outside mise. The step also removes binaries left by
the old native installers (`~/.local/bin/{claude,codex,herdr}`, `~/.local/share/claude`,
`~/.codex/packages/standalone`, `~/.opencode`); settings, sign-ins and sessions stay.

### `--paperclip` (packages/paperclip.sh)

[Paperclip](https://github.com/paperclipai/paperclip) runs Claude Code and Codex agents as a team.
The step:

1. Installs Paperclip with its own managed installer, pinned by `PAPERCLIP_VERSION` in
   `packages/paperclip.sh` (CLI shim `~/.local/bin/paperclipai`, payload `~/.paperclip/cli/`). Not
   through mise: mise's npm backend skips postinstall scripts, and the bundled PostgreSQL needs
   them. It reinstalls when the version changes or when mise prunes the Node the shim points at.
2. Onboards the `default` instance once, bound to `127.0.0.1:3100`. Data lives in
   `~/.paperclip/instances/default/`, including hourly database backups.
3. Sets `authenticated` mode (login required, still loopback-only) and turns telemetry off, in the
   instance config and in the service environment. Once the board is claimed, sign-up is closed.
4. Installs `/etc/systemd/system/paperclip.service` with `User=$USER`, so it starts with WSL. It is a
   system unit because the per-user systemd manager (`user@1000.service`) fails to start on this
   WSL ("Failed to spawn executor: Device or resource busy").
5. Waits for the service to be healthy and makes sure a board API key exists (see below).
6. Runs `../paperclip/configure.sh` with that key: imports the Keystone
   company and its agents the first time, and on every run pushes their instructions, models, skills
   and settings. Notion access is skipped until Notion is connected in the UI (Tools → App gallery
   → Notion); re-run `--paperclip` after connecting it.

**Before starting agents** — log in both CLIs with your subscriptions, never API keys:

```bash
codex login          # ChatGPT account; writes ~/.codex/auth.json
claude auth status   # must show "authMethod": "claude.ai"
```

**Why a login:** from 2026.1202.0, `local_trusted` mode gives implicit board access only to
requests Paperclip can trace to one of your own processes, so it can keep agent runs out. A Windows
browser reaches WSL through the localhost relay, which no process in the distro owns, so every page
answers "Board access required". `authenticated` mode works from both sides.

**First run (and after reinstalling the instance):** `--paperclip` pauses for you:

1. Open `http://localhost:3100` from Windows and create your account. Use `localhost`, not
   `127.0.0.1`, everywhere: the login is per hostname.
2. Claim the board with the one-time URL in the server log (swap its `127.0.0.1` for `localhost`):
   `sudo journalctl -u paperclip | grep board-claim`. Your account becomes instance admin and owner
   of the existing companies.
3. The script prints a `/cli-auth/...` link: open it in the same browser and click **Approve**. It
   then creates a non-expiring board key named `keystone-configure` and saves it to
   `~/.config/paperclip/board-api-key` (mode 600). Later runs reuse it. `PAPERCLIP_BOARD_API_KEY`
   overrides the file. To replace a key: `paperclipai token board revoke <id>`, delete the file, re-run.

**From Windows:** open `http://localhost:3100`. WSL's localhost forwarding (on by default) reaches
the loopback-bound server. If it does not, set `localhostForwarding=true` (or
`networkingMode=mirrored`) under `[wsl2]` in `%UserProfile%\.wslconfig` and run `wsl --shutdown`.
Check from PowerShell with `curl.exe -s -o NUL -w "%{http_code}" http://localhost:3100` — expect `200`.

**After a WSL restart or Windows reboot** the service starts when the distro boots, but Windows
only boots WSL when something runs `wsl`. Register a logon task once, from PowerShell, so the
distro boots and stays up (a running client keeps WSL's idle timeout from stopping it):

```powershell
$a = New-ScheduledTaskAction -Execute "wsl.exe" -Argument "-d FedoraLinux-44 --exec sleep infinity"
$t = New-ScheduledTaskTrigger -AtLogOn
$s = New-ScheduledTaskSettingsSet -ExecutionTimeLimit 0 -Hidden
Register-ScheduledTask -TaskName "WSL Paperclip" -Action $a -Trigger $t -Settings $s
```

Use your distro name from `wsl -l -v`. Verify after `wsl --shutdown` or a reboot, *before* opening a
terminal: `curl.exe -s -o NUL -w "%{http_code}" http://localhost:3100` → `200`.

**Operating it:**

```bash
sudo systemctl status paperclip     # state
journalctl -u paperclip -f          # server logs
sudo systemctl restart paperclip    # restart (interrupts running agent heartbeats)
paperclipai doctor                  # config and environment checks
```

**Upgrading:** bump `PAPERCLIP_VERSION`, run `bash install.sh --paperclip`. `paperclipai update
--rollback` flips back to the previous payload.

**Agent runs failing on DNS** (Paperclip issue #7373, WSL DNS degrading under load): set
`generateResolvConf = false` under `[network]` in `/etc/wsl.conf`, write `/etc/resolv.conf` with a
public fallback nameserver (e.g. `nameserver 1.1.1.1`), and restart WSL. Apply only if you see it.

---

## After Running

**Shell:** Run `wsl --shutdown` from PowerShell (or just close and reopen the distro) for Fish to
become your login shell.

**Docker:** Not installed inside the distro. Install Docker Desktop on Windows, then enable this
distro under **Settings → Resources → WSL Integration**. That provides the `docker` CLI and daemon
without needing systemd or a second daemon in the distro.

**Font:** Install JetBrains Mono Nerd Font on **Windows** (from `../fonts/JetBrainsMono/`) and select
it in Windows Terminal → Settings → Profiles → Fedora → Appearance → Font face. Fonts installed
inside the distro have no effect.

**Tools:** `mise ls` shows everything managed and its version. `mise up` upgrades it all. If a tool
seems missing, `mise doctor` is the first thing to run.

**Java:** comes from mise (`temurin-21`). Use SDKMan for the rest of the JVM ecosystem:
```bash
sdk install kotlin
sdk install maven
```
mise's shims are prepended *after* SDKMan's candidate paths in `config.fish`, so `java` resolves to
the mise JDK even if a SDKMan JDK is also installed.

**GitHub CLI:** `gh auth login`

**Neovim:** Run `nvim` — LazyVim auto-bootstraps and installs all plugins on first launch.

**Agentic workflow:** Every interactive Fish shell starts Herdr automatically (`config.fish`), so a
new Windows Terminal tab lands straight in the persistent session — launch `claude`, `codex`, or
`opencode` in its panes. The autostart is skipped inside Herdr's own panes (it exports `HERDR_ENV`),
in non-interactive shells, and when `HERDR_AUTOSTART=0` is set; quitting Herdr drops you back to a
plain Fish prompt rather than closing the terminal.

**Workspace template:** `herdr-workspace [PATH]` (a Fish function in
`dotfiles/dot_config/fish/functions/`) creates a workspace labelled after the directory, with seven
tabs — Research, Implement, Review, nvim, lazygit, ollama, shell — every pane a shell rooted at
`PATH`, which defaults to the current directory. Research, Implement, Review and shell get two
vertically split panes; the rest get one. Nothing is auto-started: the tabs are labelled shells, so
you choose the agent per project. Edit the `tab_template` list at the top of the function to change
the layout, and run `herdr-workspace --help` to print it.

**Persistence:** Closing Windows Terminal only detaches the Herdr client; the WSL processes keep
running. Shutting down Windows stops those processes, and Herdr restores eligible integrated agent
conversations when it starts again.

**Shift+Enter for a newline:** Agents read Shift+Enter as a newline when run directly in Windows
Terminal, but not inside Herdr. The cause is a dialect mismatch, not a keybinding. Legacy terminal
encoding has no room for a modifier on Enter — Shift+Enter is byte-identical to Enter (`CR`,
`0x0D`) — so an app that wants the distinction must negotiate one of three incompatible protocols:

| Layer | Speaks | Shift+Enter |
| --- | --- | --- |
| Windows Terminal 1.24 | win32-input-mode (`CSI ?9001h`) | full key event |
| Claude Code / Codex | win32-input-mode | works — asks in WT's dialect |
| Herdr 0.8.0 | kitty (`CSI >1u`) + modifyOtherKeys (`CSI >4;2m`) | WT understands neither |

Herdr's binary carries no `CSI ?9001h`, so its upstream request goes unanswered and it only ever
receives bare `CR` to forward — its `CSI 27;2;13~` encoding table for Shift+Enter can never fire.
Nothing in `config.toml` can fix this; there is no key event to bind. (Upstream fix: win32-input-mode
support in Herdr.)

The workaround sidesteps negotiation entirely — have Windows Terminal inject `LF` (`0x0A`, i.e.
Ctrl+J) directly, which every layer forwards as a plain byte and every agent reads as a newline. It
behaves identically inside and outside Herdr, and Ctrl+Enter keeps working. In `settings.json`:

```jsonc
"actions": [
    {
        "command": { "action": "sendInput", "input": "\n" },
        "id": "User.sendInput.newline",
        "name": "Insert newline (LF)"
    }
],
"keybindings": [
    { "id": "User.sendInput.newline", "keys": "shift+enter" }
]
```

To see what any key actually sends, run `showkey -a` in a pane and press it.

`settings.json` lives on the Windows side
(`%LOCALAPPDATA%\Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json`), outside
this repo, and Windows Terminal can rewrite it (it was reset on 2026-09-25). If Shift+Enter starts
submitting again, check that the action and keybinding above are still there. Use the `LF` binding
above, not an escape-based one such as `\u001b\r`.

---

## Repository Structure

```
setup-fedora-wsl/
├── install.sh              # Master orchestrator
├── lib/
│   └── utils.sh            # Shared logging & dnf/COPR helpers
├── packages/
│   ├── base.sh             # System layer: dnf, Fish, Fisher, Git config
│   ├── mise.sh             # mise + the shared tool manifest
│   ├── languages.sh        # C/C++, Rust (rustup), SDKMan, pynvim
│   ├── claude.sh           # Claude Code config symlinks
│   ├── agents.sh           # AI agents, Herdr, integrations, Fish completion
│   └── paperclip.sh        # Paperclip install, onboarding, system service
├── systemd/
│   └── paperclip.service   # Unit template (@USER@/@HOME@ filled in at install)
└── tests/
    ├── agents_test.sh      # Network-free agentic setup and idempotency test
    └── paperclip_test.sh   # Network-free Paperclip setup and idempotency test
```

---

## Differences vs `setup-fedora`

| Dropped | Why |
|---------|-----|
| Ghostty / Alacritty | Terminal is Windows Terminal on the host |
| JetBrains Mono Nerd Font | Fonts must be installed on Windows to have any effect |
| `--apps` (Zed, VS Code, Ulauncher) | GUI apps run on Windows; use VS Code / Zed with the WSL remote extension |
| `--gaming` | No GPU/gaming stack under WSL |
| Docker CE + docker group | Docker Desktop's WSL integration provides the CLI and daemon |

Everything else is identical. The `--mise` step and the shared tool manifest are what make this
tree nearly a copy of [`../setup-ubuntu-wsl`](../setup-ubuntu-wsl/README.md) — the two differ only in
their system-package layer.
