-- ==========================================================================
-- cn45 loader: loads the config modules in a fixed order
-- https://github.com/Suparman45
-- ==========================================================================
local cn = require("cn45")

-- Order matters: env first, style before winrules (opacity values), gamemode after
-- everything it overrides, keybinds last.
local ORDER = {
  "configs.env",
  "configs.settings",
  "configs.style",
  "configs.animations",
  "configs.winrules",
  "configs.gamemode",
  "configs.keybinds",
}

for _, name in ipairs(ORDER) do
  cn.safe_require(name)
end

-- ◆ User drop-ins: ~/.config/cn45/hypr.d/*.lua, loaded last, in name order.
--   Put personal overrides there and never touch the engine files.
do
  local dir = cn.config_dir .. "/hypr.d"
  local okp, h = pcall(function() return io.popen(string.format("ls -1 %q 2>/dev/null", dir)) end)
  if okp and h then
    for file in h:lines() do
      if file:match("%.lua$") then
        local ok, err = pcall(dofile, dir .. "/" .. file)
        if not ok then
          cn.errors[#cn.errors + 1] = file
          cn.log("ERROR", string.format("drop-in '%s' failed: %s", file, tostring(err)))
        end
      end
    end
    h:close()
  end
end

-- ◆ Report
if #cn.errors > 0 then
  cn.notify(string.format("cn45: %d module(s) failed: %s (see %s/log)",
    #cn.errors, table.concat(cn.errors, ", "), cn.state), 8000)
end

-- ◆ Autostart (once per session; not re-run by `hyprctl reload`)
if hl and type(hl.on) == "function" then
  hl.on("hyprland.start", function()
    cn.sh(cn.prefix .. " run start autorun")
  end)
else
  cn.log("WARN", "global 'hl' table not initialised, autostart skipped")
end
