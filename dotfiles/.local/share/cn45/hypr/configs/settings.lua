-- ==========================================================================
-- Settings: input, native layouts, misc behaviour
-- https://github.com/Suparman45
-- ==========================================================================
local cn = require("cn45")

cn.config({
  general = {
    -- Native Hyprland layouts only: dwindle | master | scrolling | monocle
    -- Cycle/direct switch: SUPER + ALT + SPACE / D / M / S / O (keybinds.lua)
    layout = "dwindle",
    allow_tearing = false,
    extend_border_grab_area = 15,
    hover_icon_on_border = true,
  },

  -- ◆ Layout native: dwindle ------------------------------------------------
  dwindle = {
    preserve_split = true,
    force_split = 2,                 -- new windows open right/bottom
    smart_split = false,
    smart_resizing = true,
    use_active_for_splits = true,
    default_split_ratio = 1.0,       -- even 50/50 split
    split_bias = 0,
    precise_mouse_move = true,
  },

  -- ◆ Layout native: master -------------------------------------------------
  master = {
    new_status = "master",
    new_on_top = true,
    new_on_active = "none",
    mfact = 0.5,
    orientation = "left",
    smart_resizing = true,
    drop_at_cursor = true,
    always_keep_position = false,
    focus_master_on_close = true,
    allow_small_split = false,
  },

  -- ◆ Layout native: scrolling ----------------------------------------------
  scrolling = {
    fullscreen_on_one_column = true,
    column_width = 0.5,
    focus_fit_method = 1,            -- 0 center | 1 fit | 2 clamped center
    follow_focus = 1,                -- focus may move the strip
    follow_min_visible = 0.4,
    explicit_column_widths = "0.333, 0.5, 0.667, 1.0",
    wrap_focus = true,
    wrap_swapcol = true,
    direction = "right",
  },

  -- ◆ Native window groups (tabbed containers, like Umbriel tab groups) ------
  group = {
    auto_group = false,
    insert_after_current = true,
    focus_removed_window = true,
    drag_into_group = 1,
    merge_groups_on_drag = true,
    merge_groups_on_groupbar = true,
    group_on_movetoworkspace = false,
    groupbar = {
      enabled = true,
      disable_when_only = true,
      render_titles = true,
      scrolling = true,
      middle_click_close = true,
      height = 24,
      font_size = 10,
      gaps_out = 2,
      gaps_in = 2,
      rounding = 6,
      gradients = false,
    },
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

-- ==========================================================================
-- ◆ Native layout switcher: dwindle -> master -> scrolling -> monocle.
--   Uses only built-in Hyprland layouts; no custom hl.layout.register module.
--   Workspace rules with `layout = ...` (workspaces.lua) still override the
--   global default set here.
-- ==========================================================================
do
  local order = { "dwindle", "master", "scrolling", "monocle" }
  local valid = {}
  for _, name in ipairs(order) do valid[name] = true end

  local function current_layout()
    local ok, ws = pcall(hl.get_active_workspace)
    if ok and type(ws) == "table" and type(ws.tiled_layout) == "string" then
      if valid[ws.tiled_layout] then return ws.tiled_layout end
    end
    local okc, val = pcall(hl.get_config, "general.layout")
    if okc and type(val) == "string" and valid[val] then return val end
    return "dwindle"
  end

  local function set_layout(name)
    if not valid[name] then return false end
    local ok, err = pcall(hl.config, { ["general.layout"] = name })
    if not ok then
      cn.log("ERROR", "layout '" .. tostring(name) .. "' failed: " .. tostring(err))
      return false
    end
    -- Notifications go through Noctalia (cn45 layout notify -> cn45-notify),
    -- never Hyprland's built-in notification overlay.
    cn.sh("cn45 layout notify " .. name)
    return true
  end

  local function cycle_layout()
    local cur = current_layout()
    local nxt = order[1]
    for i, name in ipairs(order) do
      if name == cur then nxt = order[(i % #order) + 1] break end
    end
    return set_layout(nxt)
  end

  cn.layout = {
    order = order,
    current = current_layout,
    set = set_layout,
    cycle = cycle_layout,
  }
end
