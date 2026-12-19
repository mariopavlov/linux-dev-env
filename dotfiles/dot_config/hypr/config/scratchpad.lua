-- The scratchpad (SUPER + S), made to look unlike a normal workspace
--
-- Managed by Chezmoi.  Source: dotfiles/dot_config/hypr/config/scratchpad.lua
-- Loaded last from ~/.config/hypr/hyprland.lua (setup-cachy-os --desktop adds
-- the require line).
--
-- The scratchpad opens on top of whatever workspace is showing, and kitty is
-- see-through, so its windows blended into the workspace behind. Now they sit
-- inset from the screen edges with a thick orange border, over a darker
-- backdrop, so an open scratchpad is obvious at a glance.

-- Margins and a thick border on the scratchpad workspace.
hl.workspace_rule({ workspace = "special:special", gaps_out = 25, border_size = 4 })

-- Orange border (Catppuccin Mocha peach) on any window while it is in the
-- scratchpad; it goes back to the normal border when moved out.
hl.window_rule({ match = { workspace = "s[true]" }, border_color = "rgb(fab387)" })

-- Darken what is behind an open scratchpad more than CachyOS's 0.3.
hl.config({ decoration = { dim_special = 0.5 } })
