-- ==========================================================================
-- Window & layer rules
-- https://github.com/Suparman45
-- ==========================================================================
local cn = require("cn45")
local T  = cn.theme or { opacity = {}, kitty_floating = true }

-- NOTE on regexes: inside Lua long strings [[...]] a backslash is literal, so a regex
-- dot is written \.  (the old file had \\. which matched a backslash, never the app).

-- ◆ Tags ---------------------------------------------------------------------
local tags = {
  browser          = { class = [[^(firefox|org\.mozilla\.firefox|zen|zen-browser|librewolf|brave|brave-browser|Brave-browser|chromium|google-chrome|vivaldi-stable|code)$]] },
  terminal         = { class = [[^(foot|kitty)$]] },
  ["terminal-pop"] = { title = [[^(Scratchpad|termfloat)$]] },
  ["file-manager"] = { class = [[^(nautilus|thunar|nemo|org\.gnome\.Nautilus)$]] },
  settings         = { class = [[^(pavucontrol|org\.pulseaudio\.pavucontrol|com\.saivert\.pwvucontrol|nmtui|nm-connection-editor|zenity|Zenity|yad|Yad|qt5ct|qt6ct|catfish)$]] },
  viewer           = { class = [[^(gnome-system-monitor|org\.gnome\.SystemMonitor|io\.missioncenter\.MissionCenter)$]] },
  im               = { class = [[^(TelegramDesktop|org\.telegram\.desktop|discord|Signal|whatsapp-desktop|vesktop)$]] },
  multimedia       = { class = [[^(mpv|vlc)$]] },
  games            = { class = [[^(steam_app_\d+|gamescope)$]] },
  gui              = { title = [[^(wallpapers|modules|configs)$]] },
  bar              = { class = [[^(noctalia)$]] },
}
for name, match in pairs(tags) do
  hl.window_rule({ name = "tag-" .. name, match = match, tag = "+" .. name })
end

-- ◆ Float / tile -------------------------------------------------------------
for _, tag in ipairs({ "settings", "viewer", "gui", "terminal-pop" }) do
  hl.window_rule({ name = "float-" .. tag, match = { tag = tag }, float = true })
end
for _, tag in ipairs({ "browser", "file-manager", "im" }) do
  hl.window_rule({ name = "tile-" .. tag, match = { tag = tag }, tile = true })
end

-- Dialogs and popups. Fields inside one `match` are ANDed, hence two rules (= OR).
hl.window_rule({
  name = "dialogs-by-title",
  match = { title = [[^(Authentication Required|Confirm|Error|Settings|Preferences|About|Properties)$]] },
  float = true, center = true,
})
hl.window_rule({
  name = "dialogs-by-class",
  match = { class = [[^(waydroid-helper|CN45 Security)$]] },
  float = true, center = true,
})

-- Picture-in-picture: small, pinned, bottom-right, always readable.
hl.window_rule({
  name = "pip",
  match = { title = [[^(Picture-in-Picture|Picture in picture)$]] },
  float = true, pin = true, keep_aspect_ratio = true, opacity = "1.0 1.0",
  size = "(monitor_w*0.25) (monitor_h*0.25)",
  move = "(monitor_w-window_w-16) (monitor_h-window_h-16)",
})

-- ◆ Size & position (relative to the monitor, not hardcoded pixels) -----------
local dock_right = "(monitor_w-window_w-16) 60"   -- under the bar, right edge
local rules = {
  { match = { class = [[^(pavucontrol|org\.pulseaudio\.pavucontrol|com\.saivert\.pwvucontrol)$]] },
    size = "400 360", move = dock_right },
  { match = { class = [[^(nmtui|nm-connection-editor)$]] },
    size = "420 380", move = dock_right },
  { match = { class = [[^(yad|Yad)$]] },
    size = "400 300", move = "((monitor_w-window_w)/2) 60" },
  { match = { tag = "terminal-pop" },
    size = "800 480", move = "(monitor_w*0.3) (monitor_h*0.2)", pin = true },
  { match = { tag = "viewer" }, size = "(monitor_w*0.5) (monitor_h*0.6)", center = true },
  { match = { tag = "gui" },    size = "(monitor_w*0.6) (monitor_h*0.7)", center = true },
  { match = { class = [[^(Alacritty|alacritty|catfish)$]] }, size = "800 900", center = true, float = true },
}
for i, rule in ipairs(rules) do
  rule.name = "size-move-" .. i
  hl.window_rule(rule)
end

-- Kitty: floating, centered, fixed size, and it may not go fullscreen/maximized.
-- Split into separate rules so each applies in order. Disable with
-- `return { kitty_floating = false }` in ~/.config/cn45/theme.lua.
if T.kitty_floating then
  local kitty = { class = [[^kitty$]] }
  hl.window_rule({ name = "kitty-float", match = kitty, float = true })
  hl.window_rule({ name = "kitty-no-fullscreen", match = kitty,
    fullscreen = false, fullscreen_state = "0 0", suppress_event = "fullscreen maximize" })
  hl.window_rule({ name = "kitty-size",   match = kitty, size = "800 900" })
  hl.window_rule({ name = "kitty-center", match = kitty, center = true })
end

-- ◆ Opacity (values live in configs/style.lua -> theme) ------------------------
for tag, value in pairs(T.opacity) do
  if type(value) == "string" then
    hl.window_rule({ name = "opacity-" .. tag, match = { tag = tag }, opacity = value })
  end
end
hl.window_rule({ name = "opacity-alacritty-catfish",
  match = { class = [[^(Alacritty|alacritty|catfish)$]] }, opacity = "0.85 0.50" })

-- Video: opaque, no blur, and never let the screen idle while it is fullscreen.
hl.window_rule({ name = "multimedia", match = { tag = "multimedia" },
  opacity = "1.0 1.0", no_blur = true, idle_inhibit = "fullscreen" })

-- Games: no effects that cost frames.
hl.window_rule({ name = "games", match = { tag = "games" },
  opacity = "1.0 1.0", no_blur = true, no_shadow = true, no_dim = true, idle_inhibit = "fullscreen" })

-- ◆ Layer rules -----------------------------------------------------------------
-- Noctalia v5 (bar, panels, dock, notifications, OSD, ...)
hl.layer_rule({
  name = "noctalia",
  match = { namespace = [[^noctalia-(bar-.+|notification|dock|panel|attached-panel|osd|window-switcher)$]] },
  no_anim = true, blur = true, blur_popups = true, ignore_alpha = 0.5,
})

-- Region selectors should appear instantly, not fade in.
hl.layer_rule({
  name = "selectors",
  match = { namespace = [[^(selection|hyprpicker|wlogout)$]] },
  no_anim = true,
})

-- Noctalia settings window
hl.window_rule({ name = "noctalia-settings",
  match = { class = [[^dev\.noctalia\.Noctalia$]] }, float = true, size = "1080 920" })
