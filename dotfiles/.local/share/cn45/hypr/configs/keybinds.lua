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

-- ==========================================================================
-- ◆ Native layouts (dwindle / master / scrolling / monocle), SUPER+ALT+...
--   Switcher lives in settings.lua (cn.layout); only native dispatchers here.
-- ==========================================================================
do
  local L = cn.layout
  if L then
    local m = mod .. " + ALT + "
    local held = { repeating = true }
    local function lay(msg) return hl.dsp.layout(msg) end
    local function set(name) return function() L.set(name) end end
    local function col_move(dir)
      return function()
        if L.current() == "scrolling" then
          hl.dispatch(hl.dsp.layout("swapcol " .. (dir == "left" and "l" or "r")))
        else
          hl.dispatch(hl.dsp.window.swap({ direction = dir }))
        end
      end
    end

    -- Pilih / cycle layout native
    bind(m .. "SPACE", function() L.cycle() end)
    bind(m .. "D", set("dwindle"))
    bind(m .. "M", set("master"))
    bind(m .. "S", set("scrolling"))
    bind(m .. "O", set("monocle"))          -- mOnocle (satu jendela)

    -- Fokus & pindah window/kolom (HJKL atau tombol arah)
    local function focus(dir) return hl.dsp.focus({ direction = dir }) end
    bind(m .. "H", focus("left"))
    bind(m .. "L", focus("right"))
    bind(m .. "K", focus("up"))
    bind(m .. "J", focus("down"))
    bind(m .. "LEFT",  focus("left"))
    bind(m .. "RIGHT", focus("right"))
    bind(m .. "UP",    focus("up"))
    bind(m .. "DOWN",  focus("down"))

    bind(m .. "SHIFT + H", col_move("left"))
    bind(m .. "SHIFT + L", col_move("right"))
    bind(m .. "SHIFT + LEFT",  col_move("left"))
    bind(m .. "SHIFT + RIGHT", col_move("right"))
    bind(m .. "SHIFT + K", hl.dsp.window.move({ direction = "up" }))
    bind(m .. "SHIFT + J", hl.dsp.window.move({ direction = "down" }))
    bind(m .. "SHIFT + UP",   hl.dsp.window.move({ direction = "up" }))
    bind(m .. "SHIFT + DOWN", hl.dsp.window.move({ direction = "down" }))

    -- Scrolling: consume/expel, lebar kolom, center, geser strip
    bind(m .. "COMMA",  lay("consume"))
    bind(m .. "PERIOD", lay("expel"))
    bind(m .. "R",       lay("colresize +conf"))
    bind(m .. "SHIFT + R", lay("colresize -conf"))
    bind(m .. "EQUAL", lay("colresize +0.05"), held)
    bind(m .. "MINUS", lay("colresize -0.05"), held)
    bind(m .. "C",     lay("center"))
    bind(m .. "PAGE_UP",   lay("move -col"), held)
    bind(m .. "PAGE_DOWN", lay("move +col"), held)

    -- Dwindle: tukar arah split
    bind(m .. "T", lay("togglesplit"))

    -- Master: tambah / kurangi master
    bind(m .. "BRACKETLEFT",  lay("removemaster"))
    bind(m .. "BRACKETRIGHT", lay("addmaster"))

    -- Window groups (tabbed native), padanan tab group Umbriel
    bind(m .. "W",            hl.dsp.group.toggle())
    bind(m .. "CTRL + LEFT",  hl.dsp.group.prev())
    bind(m .. "CTRL + RIGHT", hl.dsp.group.next())
    bind(m .. "CTRL + SHIFT + LEFT",  hl.dsp.group.move_window({ forward = false }))
    bind(m .. "CTRL + SHIFT + RIGHT", hl.dsp.group.move_window({ forward = true }))

    -- Cycle window sesuai urutan layout (termasuk monocle)
    bind(m .. "TAB",         hl.dsp.window.cycle_next({ tiled = true }), held)
    bind(m .. "SHIFT + TAB", hl.dsp.window.cycle_next({ tiled = true, next = false }), held)

    -- Maximize (padanan window-toggle-maximize Umbriel)
    bind(m .. "F", hl.dsp.window.fullscreen({ mode = "maximized", action = "toggle" }))
  end
end

-- ◆ Optional: hypremoji (~/.config/hypremoji). A missing module must not break binds.
do
  local cfg = os.getenv("XDG_CONFIG_HOME") or (cn.home .. "/.config")
  package.path = package.path .. ";" .. cfg .. "/?.lua;" .. cfg .. "/?/init.lua"
  local ok, err = pcall(require, "hypremoji.hypremoji")
  if not ok and not tostring(err):find("not found", 1, true) then
    cn.log("WARN", "hypremoji failed to load: " .. tostring(err))
  end
end
