-- The whole Hyprland keymap, described and grouped
--
-- Managed by Chezmoi.  Source: dotfiles/dot_config/hypr/config/keybinds.lua
-- Loaded last from ~/.config/hypr/hyprland.lua (setup-cachy-os --desktop adds
-- the require line). Every key CachyOS's config/binds.lua binds is bound again
-- here, with a description, so CachyOS's file stays as installed.
--
-- Noctalia's keybind cheatsheet (SUPER + K) reads this file:
--   * a numbered heading comment ("-- <n>. Name") starts a group;
--   * `desc = "…"` is the row's text (bind() hands it to Hyprland);
--   * rows keep the order they are bound in, and runs like SUPER + 1…5 with
--     the same text but the number fold into one row.
-- Keep each `desc` on the line of its bind() and last on that line.
--
-- Keys are bound by physical keycode for the number row (1..9 => 10..18,
-- 0 => 19) so they work on any keyboard layout, as CachyOS's binds.lua does.

local mainMod      = "SUPER"
local noctCall     = "noctalia msg "
local launchPrefix = "uwsm app -- "
local WORKSPACES   = 5

local function digitCode(d)
    return "code:" .. (d == 0 and 19 or (9 + d))
end

-- Drop whatever the key had (CachyOS's bind, or ours from a reload) before
-- binding it, so a key never runs two actions. opts.desc becomes Hyprland's
-- description; other opts (locked, repeating) pass through.
local function bind(key, action, opts)
    opts = opts or {}
    local hyprOpts = {}
    for k, v in pairs(opts) do
        if k == "desc" then hyprOpts["description"] = v else hyprOpts[k] = v end
    end
    pcall(hl.unbind, key)
    hl.bind(key, action, hyprOpts)
end

local function zoom(step)
    return function()
        local value = hl.get_config("cursor:zoom_factor") + step
        hl.config({ cursor = { zoom_factor = math.max(1.0, math.min(3.0, value)) } })
    end
end

-- Five persistent workspaces: CachyOS's workspaces.lua makes 1–3.
for i = 4, WORKSPACES do
    hl.workspace_rule({ workspace = tostring(i), monitor = MONITOR1, default = true, persistent = true })
end

-- 1. Applications
bind("SUPER + Return",           hl.dsp.exec_cmd(launchPrefix .. TERMINAL),              { desc = "Terminal" })
bind("SUPER + W",                hl.dsp.exec_cmd(launchPrefix .. BROWSER),               { desc = "Browser" })
bind("SUPER + E",                hl.dsp.exec_cmd(launchPrefix .. FILE_MANAGER),          { desc = "File manager" })
bind("SUPER + T",                hl.dsp.exec_cmd(launchPrefix .. EDITOR),                { desc = "Text editor" })
bind("SUPER + C",                hl.dsp.exec_cmd(launchPrefix .. CALCULATOR),            { desc = "Calculator" })
bind("XF86Calculator",           hl.dsp.exec_cmd(launchPrefix .. CALCULATOR),            { desc = "Calculator (key)" })
bind("CONTROL + SHIFT + Escape", hl.dsp.exec_cmd(launchPrefix .. TERMINAL .. " -e btop"), { desc = "System monitor (btop)" })

-- 2. System
bind("SUPER + Space",            hl.dsp.exec_cmd(noctCall .. "panel-toggle launcher"),      { desc = "App launcher" })
bind("SUPER + K",                hl.dsp.exec_cmd(noctCall .. "panel-toggle kenn/keybind-cheatsheet:cheatsheet"), { desc = "Keybinding cheatsheet" })
bind("SUPER + SHIFT + K",        hl.dsp.exec_cmd(os.getenv("HOME") .. "/.local/bin/app-keys"), { desc = "App shortcuts and CLI commands" })
bind("SUPER + CTRL + X",         hl.dsp.exec_cmd(noctCall .. "panel-toggle felipeartur/ai-usagebar:panel"),      { desc = "AI agent usage" })
bind("SUPER + X",                hl.dsp.exec_cmd(noctCall .. "panel-toggle control-center"), { desc = "Control center" })
bind("SUPER + A",                hl.dsp.exec_cmd(noctCall .. "panel-toggle control-center notifications"), { desc = "Notifications" })
bind("SUPER + V",                hl.dsp.exec_cmd(noctCall .. "panel-toggle clipboard"),     { desc = "Clipboard history" })
bind("SUPER + period",           hl.dsp.exec_cmd(noctCall .. "panel-toggle launcher /emo"), { desc = "Emoji picker" })
bind("SUPER + SHIFT + W",        hl.dsp.exec_cmd(noctCall .. "panel-toggle wallpaper"),     { desc = "Wallpaper" })
bind("SUPER + Z",                hl.dsp.exec_cmd(noctCall .. "settings-toggle"),            { desc = "Noctalia settings" })
bind("SUPER + L",                hl.dsp.exec_cmd(noctCall .. "session lock"),               { desc = "Lock screen" })
bind("SUPER + ALT + C",          hl.dsp.exec_cmd(noctCall .. "panel-toggle session"),       { desc = "Power menu" })

-- 3. Window management
bind("SUPER + Q",                hl.dsp.window.close(),                     { desc = "Close window" })
bind("SUPER + Escape",           hl.dsp.exec_cmd("hyprctl kill"),           { desc = "Force-kill a window (click it)" })
bind("SUPER + F",                hl.dsp.window.fullscreen(),                { desc = "Fullscreen" })
bind("SUPER + D",                hl.dsp.window.fullscreen({ mode = 1 }),    { desc = "Maximize (keep the bar)" })
bind("SUPER + ALT + Space",      hl.dsp.window.float({ action = "toggle" }), { desc = "Float / tile window" })
bind("SUPER + J",                hl.dsp.layout("togglesplit"),              { desc = "Swap split direction" })
bind("SUPER + Plus",             zoom(0.3),                                 { repeating = true, desc = "Zoom in" })
bind("SUPER + Minus",            zoom(-0.3),                                { repeating = true, desc = "Zoom out" })
bind("SUPER + code:86",          zoom(0.3),                                 { repeating = true, desc = "Zoom in (keypad)" })
bind("SUPER + code:82",          zoom(-0.3),                                { repeating = true, desc = "Zoom out (keypad)" })

-- 4. Focus
bind("SUPER + Left",             hl.dsp.focus({ direction = "left" }),      { desc = "Focus left" })
bind("SUPER + Right",            hl.dsp.focus({ direction = "right" }),     { desc = "Focus right" })
bind("SUPER + Up",               hl.dsp.focus({ direction = "up" }),        { desc = "Focus up" })
bind("SUPER + Down",             hl.dsp.focus({ direction = "down" }),      { desc = "Focus down" })
bind("ALT + Tab",                hl.dsp.window.cycle_next(),                { desc = "Cycle windows" })
bind("SUPER + ALT + Tab",        hl.dsp.exec_cmd(noctCall .. "window-switcher"), { desc = "Window switcher" })

-- 5. Moving windows
bind("SUPER + SHIFT + Left",     hl.dsp.window.move({ direction = "l" }),   { desc = "Move window left" })
bind("SUPER + SHIFT + Right",    hl.dsp.window.move({ direction = "r" }),   { desc = "Move window right" })
bind("SUPER + SHIFT + Up",       hl.dsp.window.move({ direction = "u" }),   { desc = "Move window up" })
bind("SUPER + SHIFT + Down",     hl.dsp.window.move({ direction = "d" }),   { desc = "Move window down" })
bind("SUPER + mouse:272",        hl.dsp.window.drag(),                      { desc = "Drag window (left mouse)" })
bind("SUPER + mouse:273",        hl.dsp.window.resize(),                    { desc = "Resize window (right mouse)" })

-- 6. Workspaces
for i = 1, WORKSPACES do
    bind(mainMod .. " + " .. digitCode(i % 10), hl.dsp.focus({ workspace = i }), { desc = "Go to workspace " .. i })
end
for i = 1, WORKSPACES do
    bind(mainMod .. " + SHIFT + " .. digitCode(i % 10), hl.dsp.window.move({ workspace = i }), { desc = "Move window to workspace " .. i })
end
for i = 1, WORKSPACES do
    bind(mainMod .. " + SHIFT + ALT + " .. digitCode(i % 10), hl.dsp.window.move({ workspace = i, follow = false }), { desc = "Send window, stay here: workspace " .. i })
end
bind("SUPER + Tab",              hl.dsp.focus({ workspace = "e+1" }),       { desc = "Next workspace" })
bind("SUPER + SHIFT + Tab",      hl.dsp.focus({ workspace = "e-1" }),       { desc = "Previous workspace" })
bind("SUPER + CONTROL + Tab",    hl.dsp.focus({ workspace = "previous" }),  { desc = "Last-used workspace" })
bind("SUPER + mouse_down",       hl.dsp.focus({ workspace = "e+1" }),       { desc = "Next workspace (scroll)" })
bind("SUPER + mouse_up",         hl.dsp.focus({ workspace = "e-1" }),       { desc = "Previous workspace (scroll)" })
bind("SUPER + CONTROL + Down",   hl.dsp.focus({ workspace = "emptym" }),    { desc = "First empty workspace" })
-- CachyOS's windowrules.lua sends games and launchers that run through Proton
-- (Battle.net, Steam games: class steam_app_*) to the workspace "gaming".
bind("SUPER + G",                hl.dsp.focus({ workspace = "name:gaming" }), { desc = "Gaming workspace (games, Battle.net)" })
bind("SUPER + SHIFT + G",        hl.dsp.window.move({ workspace = "name:gaming" }), { desc = "Move window to the gaming workspace" })
bind("SUPER + S",                hl.dsp.workspace.toggle_special(),         { desc = "Show / hide scratchpad" })
bind("SUPER + SHIFT + S",        hl.dsp.window.move({ workspace = "special" }), { desc = "Move window to scratchpad" })

-- 7. Monitors
-- CachyOS's per-monitor keys. On one monitor they repeat the workspace keys
-- above; they matter once a second monitor is plugged in.
bind("SUPER + CONTROL + Right",          hl.dsp.focus({ workspace = "m+1" }),       { desc = "Next workspace on this monitor" })
bind("SUPER + CONTROL + Left",           hl.dsp.focus({ workspace = "m-1" }),       { desc = "Previous workspace on this monitor" })
bind("SUPER + CONTROL + mouse_down",     hl.dsp.focus({ workspace = "m+1" }),       { desc = "Next workspace on this monitor (scroll)" })
bind("SUPER + CONTROL + mouse_up",       hl.dsp.focus({ workspace = "m-1" }),       { desc = "Previous workspace on this monitor (scroll)" })
bind("SUPER + CONTROL + SHIFT + Right",  hl.dsp.window.move({ workspace = "m+1" }), { desc = "Move window to next workspace on this monitor" })
bind("SUPER + CONTROL + SHIFT + Left",   hl.dsp.window.move({ workspace = "m-1" }), { desc = "Move window to previous workspace on this monitor" })
bind("SUPER + CONTROL + SHIFT + mouse_down", hl.dsp.window.move({ workspace = "m+1" }), { desc = "Move window to next workspace on this monitor (scroll)" })
bind("SUPER + CONTROL + SHIFT + mouse_up",   hl.dsp.window.move({ workspace = "m-1" }), { desc = "Move window to previous workspace on this monitor (scroll)" })
bind("SUPER + SHIFT + mouse_down",       hl.dsp.window.move({ monitor = "+1" }),    { desc = "Move window to next monitor (scroll)" })
bind("SUPER + SHIFT + mouse_up",         hl.dsp.window.move({ monitor = "-1" }),    { desc = "Move window to previous monitor (scroll)" })
for i = 1, NUM_WPM do
    bind(mainMod .. " + ALT + " .. digitCode(i % 10), hl.dsp.focus({ workspace = i }), { desc = "Any monitor: go to workspace " .. i })
end
for i = 1, NUM_WPM do
    bind(mainMod .. " + CONTROL + " .. digitCode(i % 10), hl.dsp.focus({ workspace = "m~" .. i }), { desc = "Go to this monitor's workspace " .. i })
end
for i = 1, NUM_WPM do
    bind(mainMod .. " + SHIFT + CONTROL + " .. digitCode(i % 10), hl.dsp.window.move({ workspace = "m~" .. i }), { desc = "Move window to this monitor's workspace " .. i })
end

-- 8. Media
bind("XF86AudioRaiseVolume",     hl.dsp.exec_cmd(noctCall .. "volume-up"),      { locked = true, repeating = true, desc = "Volume up" })
bind("XF86AudioLowerVolume",     hl.dsp.exec_cmd(noctCall .. "volume-down"),    { locked = true, repeating = true, desc = "Volume down" })
bind("XF86AudioMute",            hl.dsp.exec_cmd(noctCall .. "volume-mute"),    { locked = true, desc = "Mute" })
bind("XF86AudioMicMute",         hl.dsp.exec_cmd(noctCall .. "mic-mute"),       { locked = true, desc = "Mute microphone" })
bind("XF86AudioPlay",            hl.dsp.exec_cmd(noctCall .. "media toggle"),   { locked = true, desc = "Play / pause" })
bind("XF86AudioPause",           hl.dsp.exec_cmd(noctCall .. "media toggle"),   { locked = true, desc = "Play / pause (pause key)" })
bind("XF86AudioNext",            hl.dsp.exec_cmd(noctCall .. "media next"),     { locked = true, desc = "Next track" })
bind("XF86AudioPrev",            hl.dsp.exec_cmd(noctCall .. "media previous"), { locked = true, desc = "Previous track" })

-- 9. Brightness
bind("XF86MonBrightnessUp",      hl.dsp.exec_cmd(noctCall .. "brightness-up"),   { locked = true, repeating = true, desc = "Brightness up" })
bind("XF86MonBrightnessDown",    hl.dsp.exec_cmd(noctCall .. "brightness-down"), { locked = true, repeating = true, desc = "Brightness down" })

-- 10. Screenshots
bind("Print",                    hl.dsp.exec_cmd(noctCall .. "screenshot-region"),     { desc = "Screenshot a region" })
bind("SUPER + Print",            hl.dsp.exec_cmd(noctCall .. "screenshot-fullscreen"), { desc = "Screenshot the whole screen" })
-- The same two for keyboards without a Print key (SUPER + SHIFT + S is the scratchpad).
bind("SUPER + CONTROL + S",         hl.dsp.exec_cmd(noctCall .. "screenshot-region"),     { desc = "Screenshot a region" })
bind("SUPER + CONTROL + SHIFT + S", hl.dsp.exec_cmd(noctCall .. "screenshot-fullscreen"), { desc = "Screenshot the whole screen" })
bind("SUPER + P",                hl.dsp.exec_cmd("hyprpicker -a -n"),                  { desc = "Pick a colour (copies it)" })
