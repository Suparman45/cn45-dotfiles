-- ==========================================================================
-- Style: gaps, borders, rounding, blur, shadows (colors come from Noctalia)
-- https://github.com/Suparman45
-- ==========================================================================
local cn = require("cn45")
local c  = cn.palette()

-- ◆ Tunables. Override any of these from ~/.config/cn45/theme.lua (return a table).
local T = {
  gaps_in = 5, gaps_out = 10, border = 2,
  rounding = 12, rounding_power = 4.0,         -- 4.0 = squircle corners
  gradient_border = false,                      -- primary -> accent; see note below
  opacity = {                                   -- global default (per-app rules below win)
    active = 0.95, inactive = 0.88, fullscreen = 1.0,
    -- per tag: "active inactive"
    browser = "0.90 0.60", terminal = "0.70 0.50", ["terminal-pop"] = "0.85 0.65",
    ["file-manager"] = "0.85 0.75", settings = "0.80 0.70", viewer = "0.82 0.75",
    im = "0.94 0.86", gui = "0.60 0.40", bar = "0.50 0.30",
  },
  blur = { size = 8, passes = 3, noise = 0.015, contrast = 0.95, brightness = 0.9, vibrancy = 0.17 },
  shadow = { range = 24, power = 3, offset = "0 6" },
  dim_inactive = 0.08,
  kitty_floating = true,                        -- keep kitty floating 800x900 as before
}

local okt, user = pcall(dofile, cn.config_dir .. "/theme.lua")
if okt and type(user) == "table" then cn.merge(T, user) end
cn.theme = T                                    -- winrules.lua reads this

cn.config({
  general = {
    gaps_in = T.gaps_in,
    gaps_out = T.gaps_out,
    border_size = T.border,
    resize_on_border = true,
    col = {
      active_border   = cn.argb(c.primary),
      inactive_border = cn.argb(c.primary, "44"),
    },
  },

  decoration = {
    rounding = T.rounding,
    rounding_power = T.rounding_power,

    active_opacity = T.opacity.active,
    inactive_opacity = T.opacity.inactive,
    fullscreen_opacity = T.opacity.fullscreen,

    dim_inactive = T.dim_inactive > 0,
    dim_strength = T.dim_inactive,

    blur = {
      enabled = true,
      size = T.blur.size,
      passes = T.blur.passes,
      noise = T.blur.noise,
      contrast = T.blur.contrast,
      brightness = T.blur.brightness,
      vibrancy = T.blur.vibrancy,
      ignore_opacity = true,
      new_optimizations = true,
      popups = true,
      special = true,
    },

    shadow = {
      enabled = true,
      range = T.shadow.range,
      render_power = T.shadow.power,
      offset = T.shadow.offset,
      scale = 0.97,
      color = cn.argb(c.primary, "40"),
      color_inactive = cn.argb(c.primary, "18"),
    },
  },
}, "style")

-- ◆ Optional gradient border (opt-in: its Lua syntax differs between builds).
if T.gradient_border then
  cn.config({
    general = { col = { active_border = {
      colors = { cn.argb(c.primary), cn.argb(c.accent) }, angle = 45,
    } } },
  }, "style.gradient")
end
