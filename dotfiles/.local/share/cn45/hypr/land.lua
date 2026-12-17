-- ==========================================================================
-- cn45 land: entry point. Load this from ~/.config/hypr/hyprland.lua
-- https://github.com/Suparman45
-- ==========================================================================
local HOME      = os.getenv("HOME") or ("/home/" .. (os.getenv("USER") or ""))
local XDG_CONFIG = os.getenv("XDG_CONFIG_HOME") or (HOME .. "/.config")
local CN45_DATA  = os.getenv("CN45_DATA_DIR") or (HOME .. "/.local/share/cn45")

package.path = table.concat({
  XDG_CONFIG .. "/hypr/?.lua",
  XDG_CONFIG .. "/hypr/?/init.lua",
  CN45_DATA  .. "/hypr/?.lua",
  CN45_DATA  .. "/hypr/?/init.lua",
}, ";") .. ";" .. package.path

local cn = require("cn45")

-- Per-machine modules (yours, in ~/.config/hypr) first, then the engine.
local core_modules = {
  "monitors",    -- ~/.config/hypr/monitors.lua
  "workspaces",  -- ~/.config/hypr/workspaces.lua
  "loader",      -- engine: configs, drop-ins, autostart
}

for _, name in ipairs(core_modules) do
  cn.safe_require(name)
end
