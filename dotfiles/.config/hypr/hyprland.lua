-- Hyprland Home (https://github.com/Suparman45)
local HOME = os.getenv("HOME") or ("/home/" .. (os.getenv("USER") or ""))
local CN45_DATA = os.getenv("CN45_DATA_DIR") or (HOME .. "/.local/share/cn45")

package.path = CN45_DATA .. "/hypr/?.lua;" .. package.path
pcall(require, "land")

-- For Noctalia Color templates
pcall(function() require("noctalia").apply_theme() end)
