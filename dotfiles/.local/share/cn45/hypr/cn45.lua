-- ==========================================================================
-- cn45.lua: shared helpers for the cn45 Hyprland engine
-- https://github.com/Suparman45
-- ==========================================================================
local M = {}

M.version = "1.0"
M.prefix  = "cn45"   -- fixed on purpose: the bash side refuses any other prefix

M.home       = os.getenv("HOME") or ("/home/" .. (os.getenv("USER") or ""))
local xdg_cfg   = os.getenv("XDG_CONFIG_HOME") or (M.home .. "/.config")
local xdg_state = os.getenv("XDG_STATE_HOME")  or (M.home .. "/.local/state")

M.data       = os.getenv("CN45_DATA_DIR")   or (M.home .. "/.local/share/cn45")
M.config_dir = os.getenv("CN45_CONFIG_DIR") or (xdg_cfg .. "/cn45")
M.state      = os.getenv("CN45_STATE_DIR")  or (xdg_state .. "/cn45")
M.hypr_user  = xdg_cfg .. "/hypr"

-- Per-user tunables live in ~/.config/cn45/theme.lua (optional, returns a table).
-- Anything set there is merged over the defaults in configs/style.lua.
M.errors = {}

-- ◆ Logging -----------------------------------------------------------------
function M.log(level, msg)
  local line = string.format("[%s] %s: [hypr] %s", os.date("%Y-%m-%d %H:%M:%S"), level, msg)
  io.stderr:write(line .. "\n")
  local f = io.open(M.state .. "/log/cn45.ALL.log", "a")
  if f then f:write(line .. "\n"); f:close() end
end

-- On-screen message through Hyprland when the API is there; log otherwise.
function M.notify(text, ms)
  local n = hl and hl.notification
  if type(n) == "table" and type(n.create) == "function" then
    local ok = pcall(n.create, { text = text, duration = ms or 5000 })
    if ok then return end
  end
  M.log("WARN", text)
end

-- ◆ Running things ----------------------------------------------------------
function M.sh(cmd)                     -- fire and forget
  if hl and type(hl.exec_cmd) == "function" then hl.exec_cmd(cmd)
  else os.execute(cmd .. " &") end
end

function M.exec(cmd) return hl.dsp.exec_cmd(cmd) end                      -- for hl.bind
function M.ctl(args)  return hl.dsp.exec_cmd(M.prefix .. " ctrl " .. args) end
function M.run(args)  return hl.dsp.exec_cmd(M.prefix .. " run " .. args) end
function M.look(args) return hl.dsp.exec_cmd(M.prefix .. " look " .. args) end

-- ◆ Safe loading ------------------------------------------------------------
function M.safe_require(name)
  local ok, res = pcall(require, name)
  if not ok then
    M.errors[#M.errors + 1] = name
    M.log("ERROR", string.format("failed to load '%s': %s", name, tostring(res)))
    return false
  end
  return true, res
end

-- hl.config that reports instead of aborting the whole module
function M.config(tbl, label)
  local ok, err = pcall(hl.config, tbl)
  if not ok then
    M.errors[#M.errors + 1] = label or "hl.config"
    M.log("ERROR", string.format("hl.config(%s) failed: %s", label or "?", tostring(err)))
  end
  return ok
end

function M.file_exists(path)
  local f = io.open(path, "r")
  if f then f:close(); return true end
  return false
end

-- Shallow-recursive merge of b over a
function M.merge(a, b)
  for k, v in pairs(b or {}) do
    if type(v) == "table" and type(a[k]) == "table" then M.merge(a[k], v) else a[k] = v end
  end
  return a
end

-- ◆ Colors ------------------------------------------------------------------
local fallback = { primary = "33ccff", accent = "a78bfa" }

-- Noctalia writes ~/.config/hypr/noctalia-colors.lua; missing keys fall back.
function M.palette()
  local ok, t = pcall(dofile, M.hypr_user .. "/noctalia-colors.lua")
  local c = (ok and type(t) == "table") and t or {}
  c.accent = c.accent or c.tertiary or c.secondary
  return setmetatable(c, { __index = fallback })
end

-- Any of "#33ccff", "0x33ccff", "33ccffaa" -> "33ccff"
function M.hex(v, default)
  local s = tostring(v or ""):gsub("^#", ""):gsub("^0[xX]", "")
  if #s >= 6 and s:sub(1, 6):match("^%x+$") then return s:sub(1, 6) end
  return default or "33ccff"
end

-- "0xAARRGGBB" (alpha comes first)
function M.argb(hex, alpha)
  return "0x" .. (alpha or "ff") .. M.hex(hex)
end

package.loaded["cn45"] = M
return M
