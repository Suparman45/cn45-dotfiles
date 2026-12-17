-- ==========================================================================
-- Keybinds
-- https://github.com/Suparman45
-- ==========================================================================
local cn = require("cn45")
local mod = "SUPER"
local ctl, run, look, exec = cn.ctl, cn.run, cn.look, cn.exec

local function bind(keys, action, opts)
  if opts then hl.bind(keys, action, opts) else hl.bind(keys, action) end
end

-- ◆ Core / session ---------------------------------------------------------
bind(mod .. " + SHIFT + R", ctl("--refresh"))
bind(mod .. " + SHIFT + G", ctl("--gamemode"))
bind(mod .. " + SHIFT + P", ctl("--power prof-toggle"))
bind(mod .. " + SHIFT + O", ctl("--optimize"))
bind(mod .. " + Q",         hl.dsp.window.close())
bind(mod .. " + O",         run("start secure"))
bind(mod .. " + SHIFT + Q", ctl("--power exit"))
bind(mod .. " + SHIFT + L", ctl("--power lock"))
bind(mod .. " + SHIFT + S", ctl("--power freeze"))
bind(mod .. " + END",       ctl("--power menu"))
bind("ALT + CTRL + SPACE",  hl.dsp.window.float({ action = "toggle" }))

-- ◆ Fullscreen ---------------------------------------------------------------
bind(mod .. " + F", function()
  hl.dispatch(hl.dsp.window.fullscreen({ mode = "fullscreen", action = "toggle" }))
  hl.dispatch(ctl("--bars auto"))
end)
bind(mod .. " + M", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }))

-- ◆ Launchers & utilities ------------------------------------------------------
bind(mod .. " + D",           run("start launcher"))
bind(mod .. " + C",           ctl("--cmd"))
bind(mod .. " + V",           ctl("--clip"))
bind(mod .. " + CTRL + G",    look("-w gallery"))
bind(mod .. " + CTRL + C",    look("-w random"))
bind(mod .. " + CTRL + LEFT",  look("-w prev"))
bind(mod .. " + CTRL + RIGHT", look("-w next"))
bind(mod .. " + SHIFT + M",   look("--menu"))

-- ◆ Apps ---------------------------------------------------------------------------
bind(mod .. " + B",       run("start browser"))
bind(mod .. " + K",       run("start editor"))
bind(mod .. " + E",       run("start fileman"))
bind(mod .. " + RETURN",  run("start term"))
bind("ALT + CTRL + M",    run("start mail"))
bind("ALT + CTRL + RETURN", run("-s a alacritty"))

-- ◆ Focus / move / mouse ----------------------------------------------------------------
for key, dir in pairs({ LEFT = "left", RIGHT = "right", UP = "up", DOWN = "down" }) do
  bind(mod .. " + " .. key,    hl.dsp.focus({ direction = dir }))
  bind("ALT + CTRL + " .. key, hl.dsp.window.move({ direction = dir }))
end

bind(mod .. " + mouse:272", hl.dsp.window.drag(),   { mouse = true })
bind(mod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })

-- ◆ Workspaces 1-10 (key 0 = workspace 10) -----------------------------------------------
for i = 1, 10 do
  local key = i % 10
  bind(mod .. " + " .. key,          hl.dsp.focus({ workspace = i }))
  bind("ALT + SHIFT + " .. key,      hl.dsp.window.move({ workspace = i }))
  bind("ALT + CTRL + " .. key,       hl.dsp.window.move({ workspace = i, silent = true }))
end
bind(mod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }), { mouse = true })
bind(mod .. " + mouse_up",   hl.dsp.focus({ workspace = "e-1" }), { mouse = true })
bind("ALT + CTRL + S",       hl.dsp.workspace.toggle_special("magic"))

-- ◆ Volume, brightness, media: straight to Noctalia (also works on the lockscreen) ------------
local function n(args) return exec("noctalia msg " .. args) end
local held   = { locked = true, repeating = true }
local locked = { locked = true }
bind("XF86AudioRaiseVolume",  n("volume-up"),       held)
bind("XF86AudioLowerVolume",  n("volume-down"),     held)
bind("XF86AudioMute",         n("volume-mute"),     locked)
bind("XF86AudioMicMute",      n("mic-mute"),        locked)
bind("XF86MonBrightnessUp",   n("brightness-up"),   held)
bind("XF86MonBrightnessDown", n("brightness-down"), held)
bind("XF86AudioPlay",         n("media toggle"),    locked)
bind("XF86AudioNext",         n("media next"),      locked)
bind("XF86AudioPrev",         n("media previous"),  locked)
-- keyboards without media keys
bind(mod .. " + EQUAL",         n("volume-up"),       held)
bind(mod .. " + MINUS",         n("volume-down"),     held)
bind(mod .. " + SHIFT + EQUAL", n("brightness-up"),   held)
bind(mod .. " + SHIFT + MINUS", n("brightness-down"), held)
bind(mod .. " + SHIFT + N",     ctl("--night"))

-- ◆ Screenshots (Noctalia) ------------------------------------------------------------------
bind("PRINT",                look("-s area"))
bind("SHIFT + PRINT",        look("-s edit"))
bind("ALT + PRINT",          look("-s area"))
bind(mod .. " + PRINT",      look("-s window"))
bind("CTRL + PRINT",         look("-s full"))
bind("CTRL + SHIFT + PRINT", look("-s all"))
bind(mod .. " + SHIFT + C",  look("-s color"))

-- ◆ Optional: hypremoji (~/.config/hypremoji). A missing module must not break binds.
do
  local cfg = os.getenv("XDG_CONFIG_HOME") or (cn.home .. "/.config")
  package.path = package.path .. ";" .. cfg .. "/?.lua;" .. cfg .. "/?/init.lua"
  local ok, err = pcall(require, "hypremoji.hypremoji")
  if not ok and not tostring(err):find("not found", 1, true) then
    cn.log("WARN", "hypremoji failed to load: " .. tostring(err))
  end
end
