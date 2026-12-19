# CachyOS Post-Install Setup

Modular, idempotent post-install scripts for **CachyOS Linux** on Lenovo Legion / RTX 5090.

> **No secrets in this repo.** SSH keys are managed by 1Password. Git credentials and tokens are
> injected at runtime via `op run` — never stored here.

---

## Prerequisites

- CachyOS freshly installed with `paru` available (CachyOS default)
- 1Password CLI (`op`) for secret injection (recommended). `--base` installs it, so on a fresh
  machine run `bash install.sh --base` once, sign in, then use `op run` for the rest
- Internet connection

---

## Quick Start

```bash
# Clone this repo
git clone https://github.com/YOUR_USER/linux-dev-env.git
cd linux-dev-env/setup-cachy-os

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

For SSH keys: enable the **1Password SSH agent** in 1Password Settings → Developer.
The `config.fish` dotfile sets `SSH_AUTH_SOCK` automatically.

---

## Usage

```
bash install.sh [flags]

Steps:
  --all        Run all steps (base → mise → langs → apps → gaming → dotfiles → claude → agents)
  --base       System layer: paru packages, Ghostty/Alacritty, fonts, Fish + Fisher,
               Docker, Git config
  --mise       mise + every tool pinned in dotfiles/dot_config/mise/config.toml
  --langs      C/C++ toolchain, Rust (rustup), SDKMan, pynvim venv
  --apps       Zed, VS Code, VS Code Insiders, JetBrains Toolbox, Copilot CLI
  --gaming     Steam, Lutris, Heroic, Wine/Proton, MangoHud
  --dotfiles   Apply dotfiles via Chezmoi
  --claude     Symlink Claude Code config into ~/.claude/
  --agents     Install Claude Code, Codex, OpenCode, Herdr (from mise), and integrations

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
| **System** | `paru` | Compilers and debuggers, Fish (it is the login shell, so it must be a real path in `/etc/shells`), Ghostty and Alacritty, fonts, Docker, git, curl, archive and system utilities |
| **Tools** | `mise` | node, go, java, bun, python, erlang, elixir, uv, neovim, and the CLI tools — bat, chezmoi, eza, fd, fzf, gh, glab, jq, k9s, kind, lazygit, ripgrep, starship, zoxide — and the agent CLIs: claude, codex, opencode, herdr |

On a rolling distro paru's versions are already current, so this split is **not** about freshness
here. It is about this machine resolving the same tool versions, from the same manifest, as every
other machine in this repo — [`dotfiles/dot_config/mise/config.toml`](../dotfiles/dot_config/mise/config.toml),
which is byte-identical on CachyOS, Fedora, Ubuntu and both WSL trees.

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
| fish | `paru` | Shell (set as login shell) |
| kitty | `paru` | Hyprland's default terminal (CachyOS's Hyprland setup launches it and Noctalia themes it) |
| ghostty + ghostty-shell-integration | `paru extra/ghostty` | Terminal configured by the shared dotfiles |
| alacritty | `paru` | Backup terminal |
| docker + docker-compose | `paru` | Containers (user added to the `docker` group) |
| git / curl / wget / gawk / zip / unzip / htop / btop | `paru` | System utilities with no version pressure |
| 1password + 1password-cli | `paru` (AUR) | Desktop app and `op`; imports 1Password's signing key first |
| JetBrains Mono Nerd Font | repo `fonts/` | Copied to `~/.local/share/fonts` |
| Fisher + fzf.fish / bass / sponge | Fisher | Fish plugins. `nvm.fish` is gone — Node is mise's now |

### `--mise` (packages/mise.sh)

Installs mise from Arch's `extra` repo so it upgrades with `paru -Syu` while it manages everything
else, then installs every tool in the shared manifest.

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
| Rust (rustup) | `paru rustup` — Arch ships the upstream binary; mise's `rust` delegates to rustup anyway, and clippy / rustfmt / rust-analyzer are per-toolchain rustup components |
| SDKMan | Kept for kotlin, scala, maven, gradle, springboot. **The JDK itself comes from mise** |
| pynvim venv | `~/.nvim-venv` for Neovim's Python provider — uv's job |

Anaconda was **dropped**. It is a competing environment manager, and having it and mise both own
PATH invites confusing breakage. Use mise's python plus uv instead.

### `--apps` (packages/apps.sh)

| App | Source | Notes |
|-----|--------|-------|
| Zed | `paru` | `zed` |
| Zeal | `paru` | `zeal` — offline docs browser, Dash's docsets; add them in Tools → Docsets |
| Spotify | `paru` | `spotify-launcher`, from the official repos — fetches Spotify's signed client and updates it on each launch |
| Google Chrome | `paru` (AUR) | `google-chrome` — Google's official stable release, repackaged |
| VS Code | `paru` | `visual-studio-code-bin` |
| VS Code Insiders | `paru` | `visual-studio-code-insiders-bin` |
| JetBrains Toolbox | `paru` | `jetbrains-toolbox` |
| Claude Desktop | `paru` | `claude-desktop`, from the `[cachyos]` repo |
| ChatGPT desktop | OpenAI's `install-arch.sh` | Adds the signed `[openai-chatgpt]` pacman repo, installs `chatgpt-bin`; `paru -Syu` updates it after that |
| GitHub Copilot CLI | `npm` (mise's Node) | `@github/copilot` — runs as `copilot`, installed **without** sudo |
| Antigravity CLI | `paru` | `antigravity-cli`, from the `[cachyos]` repo — runs as `agy` |
| ai-usagebar | `paru` (AUR) | `ai-usagebar-bin` — CLI behind the Noctalia AI Usage panel (`Super + Ctrl + X`) |

Codex moved out of this file — it is installed by `--agents` from mise, alongside Claude Code,
OpenCode and Herdr.

### `--gaming` (packages/gaming.sh)

| Package | Notes |
|---------|-------|
| Steam | Requires multilib (auto-enabled) |
| Lutris | Wine/Proton game launcher |
| Heroic | Epic / GOG / Amazon launcher |
| wine-staging + winetricks | Windows compatibility |
| lib32-nvidia-utils | RTX 5090 32-bit libs for Steam |
| nvidia-prime | Optimus laptops only (`prime-run`). A desktop with a CPU iGPU (e.g. Ryzen 9000 + RTX 5090) is detected from the chassis type and treated as plain NVIDIA |
| vulkan-nvidia / lib32 | Vulkan for DXVK / VKD3D |
| ProtonUp-Qt | Install Proton-GE versions |
| Gamemode | Performance governor |
| MangoHud | FPS/GPU overlay (use `MANGOHUD=1 %command%`) |

### `--desktop` (packages/desktop.sh)

Hyprland + Noctalia only (skipped elsewhere).

**Workspaces.** CachyOS's own `~/.config/hypr` files are left as installed; our
changes live in `dotfiles/dot_config/hypr/config/*.lua` (applied by `--dotfiles`) and this step adds
a `require` line for each at the end of `hyprland.lua`, then reloads Hyprland and fails on config
errors. `keybinds.lua` holds the whole keymap: it binds every key CachyOS's `binds.lua` does
again, each with a description, in ten numbered groups (Applications, System, Window management,
Focus, Moving windows, Workspaces, Monitors, Media, Brightness, Screenshots). Press `Super + K` to
see it. It also adds two persistent workspaces (five in all). Changed from CachyOS:

| Keys | Action |
|------|--------|
| `Super + 1…5` | Go to workspace (CachyOS: focus monitor) |
| `Super + Shift + 1…5` | Move window there and follow it |
| `Super + Shift + Alt + 1…5` | Move window there, stay here |
| `Super + Tab` / `Super + Shift + Tab` | Next / previous workspace |
| `Super + Ctrl + Tab` | Workspace you came from |
| `Super + scroll` | Step through workspaces |
| `Super + Alt + Tab` | Noctalia window switcher (CachyOS had it on `Super + Tab`) |

**Text size.** Text is one step bigger at 100 % monitor scale: GTK apps through
`text-scaling-factor` 1.1 (set by this step), Qt apps through `qt6ct.conf` (12 pt), Noctalia through
`font_scale = 1.10` and kitty through `font_size 12`, all three in the dotfiles.

**Plugins.** Two Noctalia community plugins are enabled, and `keybinds.lua` binds them to the
same keys as Omarchy:

| Keys | Plugin | Shows |
|------|--------|-------|
| `Super + K` | `kenn/keybind-cheatsheet` | Searchable list of the live Hyprland keybindings |
| `Super + Shift + K` | `app-keys` (dotfiles script) | **Shortcuts** of Neovim, lazygit, k9s, Herdr or kitty, read from each app's config (k9s: its documented defaults). **Commands** of az, aws, terraform, kubectl, helm, gh, docker, mise and the other CLIs: browse subcommands level by level, open the full help in a terminal, or copy a `tldr` example |
| `Super + Ctrl + X` | `felipeartur/ai-usagebar` | Plan usage and reset times for Claude, Codex, Copilot, … |

The usage plugin runs the `ai-usagebar` CLI (installed by `--apps`), which reads the sign-ins the
agent CLIs already keep; `--apps` also switches on Antigravity when `agy` is installed. Its bar
widget (Claude, Codex, Antigravity) is set in `dotfiles/dot_config/noctalia/config.toml`, which is
CachyOS's default Noctalia config plus that widget. Sign in to each agent once (`claude`, `codex`,
`agy`) for its usage to show.

**Theme.** Noctalia is the desktop shell of CachyOS's Hyprland
edition: bar, launcher, notifications, lock screen, and the system-wide colour scheme. This step sets
it to the built-in **Catppuccin** scheme in dark mode (Mocha), which Noctalia pushes to Hyprland, GTK,
Qt/KDE, kitty, Alacritty and btop. Neovim, Ghostty, Herdr and Alacritty's own config are set to
Catppuccin Mocha in the shared dotfiles, so every machine matches. It needs a running Noctalia, so run
it from inside the Hyprland session.

### `--update`

Runs `paru -Syu` → `mise up` → `rustup update` → `fisher update` → `chezmoi apply`. Not part of `--all`.

### `--dotfiles` (../dotfiles/)

Applied via Chezmoi from the shared `dotfiles/` directory: Fish, Starship, Neovim (LazyVim),
Alacritty, Ghostty, mise and Herdr.

To use your own dotfiles repo instead:
```bash
chezmoi init git@github.com:YOUR_USER/dotfiles.git
chezmoi apply
```

### `--claude` (packages/claude.sh)

Symlinks everything in `claude-skills/dot-claude/` into `~/.claude/`.

### `--agents` (packages/agents.sh)

Installs the agentic terminal workflow. The four tools are mise tools, listed in the shared
[`config.toml`](../dotfiles/dot_config/mise/config.toml), so `mise up` updates them:

| Tool | Source | Notes |
|------|--------|-------|
| Claude Code | mise `claude` | Runs as `claude`; first launch prompts for authentication |
| OpenAI Codex CLI | mise `codex` | Runs as `codex`; first launch prompts for authentication |
| OpenCode | mise `opencode` | OpenCode 2 (its own installer only ships OpenCode 1). Runs as `opencode`; configure a provider with `/connect` |
| Herdr | mise `herdr` | Persistent terminal workspaces for all three agents |

The step also installs the Herdr integrations for Claude Code, Codex, and OpenCode so their native
conversation sessions can be restored after a Herdr restart. Fish completion is generated at
`~/.config/fish/completions/herdr.fish`. Re-running `--agents` skips installed binaries and refreshes
the integrations and completion file.

The agents' own updaters are off (`DISABLE_AUTOUPDATER` in `config.fish`, `"update": "disable"` in
`opencode.jsonc`), so a second copy never appears outside mise. The step also removes binaries left by
the old native installers (`~/.local/bin/{claude,codex,herdr}`, `~/.local/share/claude`,
`~/.codex/packages/standalone`, `~/.opencode`) and uninstalls system-package copies (`openai-codex`,
`claude-code`, `opencode`); settings, sign-ins and sessions stay.

---

## After Running

**Docker:** Log out and back in (or run `newgrp docker`) for the group change to take effect.

**Shell:** Log out and back in for Fish to become your login shell.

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
new terminal tab lands straight in the persistent session — launch `claude`, `codex`, or `opencode`
in its panes. The autostart is skipped inside Herdr's own panes (it exports `HERDR_ENV`), in
non-interactive shells, and when `HERDR_AUTOSTART=0` is set; quitting Herdr drops you back to a plain
Fish prompt rather than closing the terminal.

**Workspace template:** `herdr-workspace [PATH]` (a Fish function in
`dotfiles/dot_config/fish/functions/`) creates a workspace labelled after the directory, with seven
tabs — Research, Implement, Review, nvim, lazygit, ollama, shell — every pane a shell rooted at
`PATH`, which defaults to the current directory. Run `herdr-workspace --help` to print the layout.

---

## Repository Structure

```
setup-cachy-os/
├── install.sh              # Master orchestrator
├── lib/
│   └── utils.sh            # Shared logging & paru helpers
├── packages/
│   ├── base.sh             # System layer: paru, terminals, fonts, Fish, Docker, Git
│   ├── mise.sh             # mise + the shared tool manifest
│   ├── languages.sh        # C/C++, Rust (rustup), SDKMan, pynvim
│   ├── apps.sh             # Zed, VS Code, JetBrains Toolbox, Copilot CLI
│   ├── gaming.sh           # Steam, Lutris, Heroic, Wine/Proton
│   ├── desktop.sh          # Hyprland/Noctalia: workspace keys, Catppuccin Mocha
│   ├── claude.sh           # Claude Code config symlinks
│   └── agents.sh           # AI agents, Herdr, integrations, Fish completion
└── tests/
    └── agents_test.sh      # Network-free agentic setup and idempotency test
```

Dotfiles are **not** local to this directory — they live in the shared
[`../dotfiles/`](../dotfiles/) tree and are applied with Chezmoi.

---

## Future Platforms

- [`setup-macos/`](../setup-macos/README.md) — Homebrew-based
