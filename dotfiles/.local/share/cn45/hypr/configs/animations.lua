-- ==========================================================================
-- Animations: smooth, short, GPU-friendly (no endless border-angle loop)
-- https://github.com/Suparman45
-- ==========================================================================
local cn = require("cn45")

-- "smooth" (default), "snappy" (faster), "off"
local PRESET = os.getenv("CN45_ANIM") or "smooth"
local SCALE  = ({ smooth = 1.0, snappy = 0.65 })[PRESET] or 1.0

cn.config({ animations = { enabled = (PRESET ~= "off") } }, "animations")
if PRESET == "off" then return end

-- ◆ Curves
local curves = {
  easeOutQuint  = { { 0.23, 1.00 }, { 0.32, 1.00 } },
  easeInOutCubic = { { 0.65, 0.05 }, { 0.36, 1.00 } },
  linear        = { { 0.00, 0.00 }, { 1.00, 1.00 } },
  almostLinear  = { { 0.50, 0.50 }, { 0.75, 1.00 } },
  quick         = { { 0.15, 0.00 }, { 0.10, 1.00 } },
}
for name, points in pairs(curves) do
  hl.curve(name, { type = "bezier", points = points })
end

-- ◆ Rules
local rules = {
  { leaf = "global",           speed = 10,   bezier = "default" },
  { leaf = "border",           speed = 5.4,  bezier = "easeOutQuint" },
  { leaf = "windows",          speed = 4.8,  bezier = "easeOutQuint" },
  { leaf = "windowsIn",        speed = 4.1,  bezier = "easeOutQuint", style = "popin 87%" },
  { leaf = "windowsOut",       speed = 1.5,  bezier = "linear",       style = "popin 87%" },
  { leaf = "fadeIn",           speed = 1.7,  bezier = "almostLinear" },
  { leaf = "fadeOut",          speed = 1.5,  bezier = "almostLinear" },
  { leaf = "fade",             speed = 3.0,  bezier = "quick" },
  { leaf = "layers",           speed = 3.8,  bezier = "easeOutQuint" },
  { leaf = "layersIn",         speed = 4.0,  bezier = "easeOutQuint", style = "fade" },
  { leaf = "layersOut",        speed = 1.5,  bezier = "linear",       style = "fade" },
  { leaf = "fadeLayersIn",     speed = 1.8,  bezier = "almostLinear" },
  { leaf = "fadeLayersOut",    speed = 1.4,  bezier = "almostLinear" },
  { leaf = "workspaces",       speed = 1.9,  bezier = "almostLinear", style = "fade" },
  { leaf = "workspacesIn",     speed = 1.2,  bezier = "almostLinear", style = "fade" },
  { leaf = "workspacesOut",    speed = 1.9,  bezier = "almostLinear", style = "fade" },
  { leaf = "specialWorkspace", speed = 4.0,  bezier = "easeOutQuint", style = "slidefade 20%" },
}

for _, r in ipairs(rules) do
  -- Hyprland speed is a duration (in 100 ms steps): a LOWER number is a FASTER animation.
  r.speed = (r.leaf == "global") and r.speed or (r.speed * SCALE)
  r.enabled = true
  hl.animation(r)
end
