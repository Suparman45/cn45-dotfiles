-- ==========================================================================
-- Environment variables
-- https://github.com/Suparman45
-- ==========================================================================
local cn = require("cn45")

-- hl.env is the native way; the others are fallbacks for older builds.
local function set_env(name, value)
  if os.getenv(name) then return end            -- never override the login environment
  local v = tostring(value)
  if type(hl.env) == "function" then
    hl.env(name, v)
  elseif hl.dsp and type(hl.dsp.env) == "function" then
    hl.dsp.env(name, v)
  else
    cn.sh(string.format("hyprctl keyword env %s,%s", name, v))
  end
end

local env = {
  -- Desktop / session
  XDG_CURRENT_DESKTOP = "Hyprland",
  XDG_SESSION_DESKTOP = "Hyprland",
  XDG_SESSION_TYPE    = "wayland",

  -- Toolkit backends
  GDK_BACKEND      = "wayland,x11,*",   -- was "wayland,x11;*" (invalid separator)
  QT_QPA_PLATFORM  = "wayland;xcb",
  CLUTTER_BACKEND  = "wayland",
  SDL_VIDEODRIVER  = "wayland,x11",
  _GLFW_USE_WAYLAND = "1",

  -- Scaling & decoration
  GDK_SCALE                           = "1",
  QT_SCALE_FACTOR                     = "1",
  QT_AUTO_SCREEN_SCALE_FACTOR         = "1",
  QT_WAYLAND_DISABLE_WINDOWDECORATION = "1",

  -- Qt appearance
  QT_STYLE_OVERRIDE       = "kvantum",
  QT_QPA_PLATFORMTHEME    = "qt6ct",
  QT_QUICK_CONTROLS_STYLE = "org.kde.desktop",
  QS_ICON_THEME           = "Sweet-Rainbow",

  -- Apps: Wayland-native + performance
  MOZ_ENABLE_WAYLAND           = "1",
  MOZ_WEBRENDER                = "1",
  ELECTRON_OZONE_PLATFORM_HINT = "auto",
  _JAVA_AWT_WM_NONREPARENTING  = "1",
  GST_VAAPI_ALL_DRIVERS        = "1",

  -- Fcitx5 input method
  GTK_IM_MODULE  = "fcitx",
  QT_IM_MODULE   = "fcitx",
  XMODIFIERS     = "@im=fcitx",
  INPUT_METHOD   = "fcitx",
  SDL_IM_MODULE  = "fcitx",
  GLFW_IM_MODULE = "ibus",   -- intentional: kitty/GLFW talk to fcitx5 through its ibus frontend

  -- Hyprland / Aquamarine. NOTE: the compositor reads these at startup, so they only
  -- take effect when also exported by the session (uwsm env, login shell, greeter).
  HYPRLAND_NO_RT          = "1",
  HYPRLAND_LOG_WLR        = "0",
  HYPRLAND_DISABLE_SPLASH = "1",
  AQ_TRACE                = "0",
  AQ_MGPU_NO_EXPLICIT     = "1",
  AQ_NO_MODIFIERS         = "1",
}

for name, value in pairs(env) do set_env(name, value) end
