-- ==========================================================================
-- Gamemode: strips every effect when the state file exists
--   toggle with: cn45 ctrl --gamemode   (SUPER + SHIFT + G)
-- The file is written by cn45-ctrl.sh, which then runs `hyprctl reload`.
-- https://github.com/Suparman45
-- ==========================================================================
local cn = require("cn45")

if not cn.file_exists(cn.state .. "/gamemode.state") then return end

cn.config({
  animations = { enabled = false },
  general = { gaps_in = 0, gaps_out = 0, border_size = 1 },
  decoration = {
    rounding = 0,
    active_opacity = 1.0, inactive_opacity = 1.0, fullscreen_opacity = 1.0,
    dim_inactive = false,
    blur   = { enabled = false },
    shadow = { enabled = false },
  },
}, "gamemode")

-- Declared after every other rule, so it wins over per-app opacity.
hl.window_rule({ name = "gamemode-opaque", match = { class = ".*" },
  opacity = "1.0 1.0", no_blur = true, no_shadow = true })

cn.log("INFO", "gamemode active")
