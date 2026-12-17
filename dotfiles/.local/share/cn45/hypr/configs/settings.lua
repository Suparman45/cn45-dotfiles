-- ==========================================================================
-- Settings: input, layouts, misc behaviour
-- https://github.com/Suparman45
-- ==========================================================================
local cn = require("cn45")

cn.config({
  general = {
    layout = "dwindle",              -- "dwindle" or "master"
    allow_tearing = false,
    extend_border_grab_area = 15,
    hover_icon_on_border = true,
  },

  dwindle = {
    preserve_split = true,
    force_split = 2,                 -- new windows open right/bottom
  },

  master = {
    new_status = "master",
    new_on_top = true,
    mfact = 0.5,
  },

  input = {
    kb_layout = "us",
    kb_variant = "",
    kb_model = "",
    kb_options = "",
    kb_rules = "",

    repeat_rate = 50,
    repeat_delay = 300,
    sensitivity = 1,
    -- accel_profile = "flat",

    numlock_by_default = true,
    left_handed = false,

    follow_mouse = 1,
    mouse_refocus = true,
    float_switch_override_focus = false,

    touchpad = {
      disable_while_typing = true,
      natural_scroll = true,
      clickfinger_behavior = false,
      middle_button_emulation = false,
      tap_to_click = true,
      drag_lock = false,
    },
    touchdevice = { enabled = true },
    tablet = { transform = 0, left_handed = false },
  },

  misc = {
    disable_hyprland_logo = true,
    disable_splash_rendering = true,
    force_default_wallpaper = 0,     -- Noctalia draws the wallpaper
    vrr = 2,                         -- fullscreen only
    mouse_move_enables_dpms = true,
    key_press_enables_dpms = true,
    enable_swallow = false,
    swallow_regex = "^(kitty)$",
    focus_on_activate = false,
    initial_workspace_tracking = 0,
    middle_click_paste = false,
    animate_manual_resizes = true,
    animate_mouse_windowdragging = true,
    enable_anr_dialog = true,
    anr_missed_pings = 15,
  },

  binds = {
    workspace_back_and_forth = true,
    allow_workspace_cycles = true,
    pass_mouse_when_bound = false,
  },

  xwayland = { enabled = true, force_zero_scaling = true },
  render   = { direct_scanout = 0 },

  cursor = {
    sync_gsettings_theme = true,
    no_hardware_cursors = 2,         -- auto
    enable_hyprcursor = true,
    warp_on_change_workspace = 2,
    no_warps = true,
    hide_on_key_press = true,
    inactive_timeout = 5,            -- hide an idle cursor after 5 s
  },

  ecosystem = { no_update_news = true, no_donation_nag = true },
}, "settings")

-- ◆ Gestures: the old workspace_swipe_* options were replaced by gesture rules.
--   Guarded, so an older/newer build without hl.gesture just skips them.
if type(hl.gesture) == "function" then
  local ok, err = pcall(hl.gesture, { fingers = 3, direction = "horizontal", action = "workspace" })
  if not ok then cn.log("WARN", "hl.gesture rejected: " .. tostring(err)) end
end
