-- Workspace keys and five workspaces, on top of CachyOS's Hyprland defaults
--
-- Managed by Chezmoi.  Source: dotfiles/dot_config/hypr/config/workspace-binds.lua
-- Loaded last from ~/.config/hypr/hyprland.lua (setup-cachy-os --desktop adds
-- the require line), so it overrides config/binds.lua and config/workspaces.lua
-- without editing those CachyOS files.
--
--   SUPER + 1..5                go to workspace 1..5
--   SUPER + SHIFT + 1..5        move window to workspace 1..5 and follow it
--   SUPER + SHIFT + ALT + 1..5  move window to workspace 1..5, stay here
--   SUPER + TAB                 next workspace
--   SUPER + SHIFT + TAB         previous workspace
--   SUPER + CTRL + TAB          the workspace you came from
--   SUPER + scroll              step through workspaces
--   SUPER + ALT + TAB           Noctalia window switcher (was SUPER + TAB)
--
-- Keys are bound by physical keycode (1..9 => 10..18, 0 => 19) so they work on
-- any keyboard layout, as CachyOS's binds.lua does.

local mainMod   = "SUPER"
local WORKSPACES = 5

local function digitCode(d)
    return "code:" .. (d == 0 and 19 or (9 + d))
end

-- Drop a CachyOS bind before rebinding the key; binding a key twice would run
-- both actions. pcall: a key CachyOS never bound is not an error.
local function rebind(key, action)
    pcall(hl.unbind, key)
    hl.bind(key, action)
end

-- ── Five persistent workspaces ────────────────────────────────────────────────
-- CachyOS's workspaces.lua makes 1–3; add 4 and 5 on the same monitor.
for i = 4, WORKSPACES do
    hl.workspace_rule({ workspace = tostring(i), monitor = MONITOR1, default = true, persistent = true })
end

-- ── Switch / move by number ───────────────────────────────────────────────────
-- CachyOS uses SUPER + 1..3 for monitors and SUPER + SHIFT + 1..3 to move a
-- window to a monitor; here they are for workspaces.
for i = 1, WORKSPACES do
    local key = digitCode(i % 10)
    rebind(mainMod .. " + " .. key,                 hl.dsp.focus({ workspace = i }))
    rebind(mainMod .. " + SHIFT + " .. key,         hl.dsp.window.move({ workspace = i }))
    rebind(mainMod .. " + SHIFT + ALT + " .. key,   hl.dsp.window.move({ workspace = i, follow = false }))
end

-- ── Tab and scroll between workspaces ────────────────────────────────────────
rebind(mainMod .. " + Tab",             hl.dsp.focus({ workspace = "e+1" }))
rebind(mainMod .. " + SHIFT + Tab",     hl.dsp.focus({ workspace = "e-1" }))
rebind(mainMod .. " + CONTROL + Tab",   hl.dsp.focus({ workspace = "previous" }))
rebind(mainMod .. " + mouse_down",      hl.dsp.focus({ workspace = "e+1" }))
rebind(mainMod .. " + mouse_up",        hl.dsp.focus({ workspace = "e-1" }))

-- Noctalia's window switcher keeps a key.
rebind(mainMod .. " + ALT + Tab",       hl.dsp.exec_cmd("noctalia msg window-switcher"))
