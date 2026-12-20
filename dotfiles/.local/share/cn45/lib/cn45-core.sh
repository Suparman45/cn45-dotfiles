#!/usr/bin/env bash
# =============================================================================
# CN45 Core
# Logging, path conventions, shared helpers and the Noctalia bridge.
# https://github.com/Suparman45
# =============================================================================

# ------------------------------
# Source detection (must run at top level)
# ------------------------------
_CN45_SOURCED=0
if [[ "${BASH_SOURCE[0]}" != "$0" ]]; then
    _CN45_SOURCED=1
fi

# Load guard: sourcing twice is a no-op (never export this variable).
if (( _CN45_SOURCED )) && [[ -n "${_CN45_CORE_LOADED:-}" ]]; then
    return 0
fi
_CN45_CORE_LOADED=1

# Strict mode only when executed; a sourced file must not change the caller's options.
if (( ! _CN45_SOURCED )); then
    set -Eeuo pipefail
    umask 077
fi

# ------------------------------
# Identity
# ------------------------------
PREFIX="${PREFIX:-cn45}"

# Security: the expected prefix is hardcoded and read-only, so it cannot be
# redirected through the environment (PREFIX is used to build command names).
readonly CN45_EXPECTED_PREFIX="cn45"
if [[ "$PREFIX" != "$CN45_EXPECTED_PREFIX" ]]; then
    printf '%s\n' "[FATAL] PREFIX not set correctly! Script execution blocked for safety." >&2
    if (( _CN45_SOURCED )); then return 1; else exit 1; fi
fi

# ------------------------------
# XDG base paths
# ------------------------------
export XDG_CONFIG_HOME="${XDG_CONFIG_HOME:-$HOME/.config}"
export XDG_DATA_HOME="${XDG_DATA_HOME:-$HOME/.local/share}"
export XDG_STATE_HOME="${XDG_STATE_HOME:-$HOME/.local/state}"
export XDG_CACHE_HOME="${XDG_CACHE_HOME:-$HOME/.cache}"

# CN45 structure
export CN45_CONFIG_DIR="${CN45_CONFIG_DIR:-$XDG_CONFIG_HOME/cn45}"
export CN45_CACHE_DIR="${CN45_CACHE_DIR:-$XDG_CACHE_HOME/cn45}"
export CN45_DATA_DIR="${CN45_DATA_DIR:-$XDG_DATA_HOME/cn45}"
export CN45_STATE_DIR="${CN45_STATE_DIR:-$XDG_STATE_HOME/cn45}"
export CN45_LIB_DIR="${CN45_LIB_DIR:-$CN45_DATA_DIR/lib}"

CN45_VERSION="unknown"
if [[ -r "$CN45_DATA_DIR/VERSION" ]]; then
    read -r CN45_VERSION < "$CN45_DATA_DIR/VERSION" || true
fi

# Media paths (consumed by other cn45 modules)
export WALL_DIR="${WALL_DIR:-$HOME/Pictures/wallpapers}"
export SSHOT_DIR="${SSHOT_DIR:-$HOME/Pictures/Screenshots}"
export MPV_DIR="${MPV_DIR:-$HOME/Videos/mpvpapers}"

# Runtime paths (consumed by other cn45 modules)
export _RUN_DIR="$CN45_LIB_DIR/run"
export _LOOK_DIR="$CN45_LIB_DIR/look"
export _CTRL_DIR="$CN45_LIB_DIR/ctrl"

# Noctalia settings
NOCTALIA_BIN="${NOCTALIA_BIN:-noctalia}"
NOCT_SLICE="${NOCT_SLICE:-a}"            # a=app b=background s=session
NOCT_UNIT_TYPE="${NOCT_UNIT_TYPE:-scope}" # scope keeps stdio/exit code attached

# ------------------------------
# Logging configuration
# ------------------------------
CN45_LOG_DIR="${CN45_LOG_DIR:-$CN45_STATE_DIR/log}"
CN45_LOG_FILE="$CN45_LOG_DIR/cn45.ALL.log"   # every level; oldest first (use `tac`)
CN45_LOG_LOCK="$CN45_LOG_DIR/.lock"
CN45_LOG_MAX_SIZE="${CN45_LOG_MAX_SIZE:-$((5 * 1024 * 1024))}"
CN45_LOG_KEEP="${CN45_LOG_KEEP:-5}"          # rotated files kept per log
DEBUG="${DEBUG:-0}"                          # 1 = print DEBUG lines to stderr
CN45_DEBUG_STATUS="${CN45_DEBUG_STATUS:-1}"  # 1 = mirror WARN/ERROR into DEBUG log

# ------------------------------
# Tiny helpers
# ------------------------------
cn45-has() { command -v "$1" >/dev/null 2>&1; }

_cn45_log_init() {
    local lvl
    mkdir -p -m 700 -- "$CN45_LOG_DIR" 2>/dev/null || return 0
    chmod 700 -- "$CN45_LOG_DIR" 2>/dev/null || true
    for lvl in ALL WARN ERROR SUCCESS DEBUG; do
        ( umask 077; touch -- "$CN45_LOG_DIR/cn45.$lvl.log" ) 2>/dev/null || true
    done
    return 0
}
_cn45_log_init

_cn45_file_size() {
    stat -c%s -- "$1" 2>/dev/null || stat -f%z -- "$1" 2>/dev/null || echo 0
}

# Rotate when the file is too big, then prune old copies. Call while holding the lock.
_cn45_log_rotate() {
    local file="$1" size
    [[ -f "$file" ]] || return 0
    size="$(_cn45_file_size "$file")"
    if (( size >= CN45_LOG_MAX_SIZE )); then
        mv -- "$file" "$file.$(date '+%Y%m%d_%H%M%S')" 2>/dev/null || return 0
        ( umask 077; touch -- "$file" ) 2>/dev/null || true
        { ls -1t -- "$file".* 2>/dev/null | tail -n +"$((CN45_LOG_KEEP + 1))" | xargs -r rm -f -- ; } 2>/dev/null || true
    fi
    return 0
}

# Append one line. Plain O_APPEND writes of a single line are atomic, so no lock is
# needed on the hot path (this removes a fork + flock per log line). The size check
# is amortised: it runs on ~1 in 25 writes, and only that part takes the lock.
_cn45_append() {
    local file="$1" line="$2"
    if (( RANDOM % 25 == 0 )); then
        if cn45-has flock; then
            ( flock -x 9 || exit 0; _cn45_log_rotate "$file" ) 9>>"$CN45_LOG_LOCK" 2>/dev/null || true
        else
            _cn45_log_rotate "$file"
        fi
    fi
    printf '%s\n' "$line" >> "$file" 2>/dev/null || true
    return 0
}

_cn45_log_base() {
    local level="$1" color="$2" msg="$3" ts line
    printf -v ts '%(%Y-%m-%d %H:%M:%S)T' -1     # builtin: no `date` fork
    line="[$ts] $level: $msg"

    if [[ "$level" != "DEBUG" || "$DEBUG" == "1" ]]; then
        if [[ -t 2 && -z "${NO_COLOR:-}" ]]; then
            printf '\033[1;%sm%s\033[0m\n' "$color" "$line" >&2
        else
            printf '%s\n' "$line" >&2
        fi
    fi

    _cn45_append "$CN45_LOG_FILE" "$line"
    [[ "$level" == "INFO" ]] || _cn45_append "$CN45_LOG_DIR/cn45.$level.log" "$line"

    if [[ "$CN45_DEBUG_STATUS" == "1" && ( "$level" == "WARN" || "$level" == "ERROR" ) ]]; then
        _cn45_append "$CN45_LOG_DIR/cn45.DEBUG.log" "[AUTO-DEBUG][$level] $line"
    fi
    return 0
}

# Public API:  cn45-log <-i|-w|-e|-s|-d> <message...>
cn45-log() {
    local level="${1:-}"
    shift || true
    case "$level" in
        -i) _cn45_log_base "INFO"    34 "$*" ;;
        -w) _cn45_log_base "WARN"    33 "$*" ;;
        -e) _cn45_log_base "ERROR"   31 "$*" ;;
        -s) _cn45_log_base "SUCCESS" 32 "$*" ;;
        -d) _cn45_log_base "DEBUG"   90 "$*" ;;
        *)  _cn45_log_base "WARN"    33 "Unknown log level: ${level:-<empty>}" ;;
    esac
}

if (( ! _CN45_SOURCED )); then
    trap '_rc=$?; cn45-log -e "Error at line $LINENO (exit $_rc): $BASH_COMMAND"' ERR
fi

# ------------------------------
# Source-aware exit helpers
# ------------------------------
_is_sourced() { (( _CN45_SOURCED )); }

_safe_fail() {
    local code="${1:-1}" msg="${2:-}"
    [[ -z "$msg" ]] || cn45-log -e "$msg"
    if _is_sourced; then return "$code"; else exit "$code"; fi
}

# Log an error and stop. When sourced use:  cn45-die "msg" || return
cn45-die() {
    cn45-log -e "$*"
    _safe_fail 1
}

# ------------------------------
# Notifications (single place to fix if Noctalia's IPC changes)
# ------------------------------
# cn45-notify <title> [body] [timeout_ms] [icon] [urgency]
# The icon is a Noctalia/Tabler glyph name (e.g. layout-grid) and urgency is
# low|normal|critical. Noctalia gets a JSON payload so the toast is styled with
# its palette; notify-send is only a fallback when Noctalia is unreachable.
cn45-notify() {
    local title="${1:-}" body="${2:-}" ms="${3:-3000}" icon="${4:-}" urgency="${5:-normal}"
    [[ "$ms" =~ ^[0-9]+$ ]] || ms=3000
    case "$urgency" in
        low|normal|critical) ;;
        *) urgency=normal ;;
    esac

    if cn45-has "$NOCTALIA_BIN"; then
        if cn45-has jq; then
            local payload
            payload="$(jq -cn \
                --arg app "cn45" --arg summary "$title" --arg body "$body" \
                --arg icon "$icon" --arg urgency "$urgency" --argjson timeout "$ms" \
                '{app_name:$app,summary:$summary,body:$body,urgency:$urgency,timeout_ms:$timeout} + (if $icon != "" then {icon:$icon} else {} end)' \
                2>/dev/null)" || payload=""
            if [[ -n "$payload" ]] && "$NOCTALIA_BIN" msg notification-show "$payload" >/dev/null 2>&1; then
                return 0
            fi
        fi
        local -a args=("$title")
        if [[ -n "$body" ]]; then
            args+=("$body")
        fi
        if "$NOCTALIA_BIN" msg notification-show "${args[@]}" >/dev/null 2>&1; then
            return 0
        fi
    fi
    if cn45-has notify-send; then
        local -a ns=(-a "CN45" -u "$urgency" -t "$ms")
        if [[ -n "$icon" ]]; then ns+=(-i "$icon"); fi
        ns+=("$title")
        if [[ -n "$body" ]]; then
            ns+=("$body")
        fi
        notify-send "${ns[@]}" || true
    fi
    return 0
}

# cn45-hypr <lua-dispatcher> <legacy args...>
# Hyprland >= 0.55 dengan config Lua memakai sintaks hl.dsp.*; versi lama memakai yang lama.
cn45-hypr() {
    local lua="$1"; shift
    [[ "$(hyprctl dispatch "$lua" 2>/dev/null)" == ok ]] && return 0
    [[ "$(hyprctl dispatch "$@" 2>/dev/null)" == ok ]]
}

# ------------------------------
# Compositor abstraction (Hyprland + Umbriel)
# ------------------------------
# Echoes "hyprland", "umbriel", or "unknown". CN45_COMPOSITOR overrides auto-detection.
cn45_compositor() {
    local forced="${CN45_COMPOSITOR:-}" desk="${XDG_CURRENT_DESKTOP:-} ${XDG_SESSION_DESKTOP:-}"
    if [[ -n "$forced" ]]; then
        case "${forced,,}" in
            hyprland|hypr) printf 'hyprland\n'; return 0 ;;
            umbriel)       printf 'umbriel\n';  return 0 ;;
            *) cn45-log -w "[COMP] Unknown CN45_COMPOSITOR: $forced" ;;
        esac
    fi
    if [[ -n "${UMBRIEL_SOCKET:-}" || "${desk,,}" == *umbriel* ]]; then
        printf 'umbriel\n'; return 0
    fi
    if [[ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" || "${desk,,}" == *hyprland* ]]; then
        printf 'hyprland\n'; return 0
    fi
    if cn45-has umbriel && umbriel windows --json >/dev/null 2>&1; then
        printf 'umbriel\n'; return 0
    fi
    if cn45-has hyprctl && hyprctl version >/dev/null 2>&1; then
        printf 'hyprland\n'; return 0
    fi
    if pgrep -x umbriel >/dev/null 2>&1; then
        printf 'umbriel\n'; return 0
    fi
    printf 'unknown\n'
}

cn45_compositor_reload() {
    case "$(cn45_compositor)" in
        umbriel)
            cn45-has umbriel || { cn45-log -e "[COMP] umbriel CLI not found"; return 1; }
            umbriel msg config-reload >/dev/null
            ;;
        hyprland)
            cn45-has hyprctl || { cn45-log -e "[COMP] hyprctl not found"; return 1; }
            hyprctl reload >/dev/null
            ;;
        *)
            if cn45-has hyprctl && hyprctl version >/dev/null 2>&1; then
                hyprctl reload >/dev/null
            elif cn45-has umbriel && umbriel outputs --json >/dev/null 2>&1; then
                umbriel msg config-reload >/dev/null
            else
                cn45-log -e "[COMP] no running Hyprland or Umbriel session detected"
                return 1
            fi
            ;;
    esac
}

cn45_compositor_window_ids() {
    case "$(cn45_compositor)" in
        umbriel)
            umbriel windows --json 2>/dev/null | jq -r '.[] | .id // empty' 2>/dev/null || true
            ;;
        hyprland)
            hyprctl clients -j 2>/dev/null | jq -r '.[].address // empty' 2>/dev/null || true
            ;;
        *)
            if cn45-has hyprctl && hyprctl version >/dev/null 2>&1; then
                hyprctl clients -j 2>/dev/null | jq -r '.[].address // empty' 2>/dev/null || true
            elif cn45-has umbriel && umbriel outputs --json >/dev/null 2>&1; then
                umbriel windows --json 2>/dev/null | jq -r '.[] | .id // empty' 2>/dev/null || true
            fi
            ;;
    esac
}

# cn45_compositor_close_window <window-id>: ask the window to close gracefully.
cn45_compositor_close_window() {
    local id="${1:-}"
    [[ -n "$id" ]] || return 1
    case "$(cn45_compositor)" in
        umbriel)  umbriel msg window-close "$id" >/dev/null 2>&1 ;;
        hyprland) cn45-hypr "hl.dsp.window.close({ window = \"address:$id\" })" closewindow "address:$id" ;;
        *)
            if cn45-has hyprctl && hyprctl version >/dev/null 2>&1; then
                cn45-hypr "hl.dsp.window.close({ window = \"address:$id\" })" closewindow "address:$id"
            elif cn45-has umbriel && umbriel outputs --json >/dev/null 2>&1; then
                umbriel msg window-close "$id" >/dev/null 2>&1
            else
                return 1
            fi
            ;;
    esac
}

# cn45_compositor_focus_workspace <index>: switch to a 1-based workspace position.
cn45_compositor_focus_workspace() {
    local index="${1:-1}"
    case "$(cn45_compositor)" in
        umbriel)  umbriel msg workspace-switch --index "$index" >/dev/null 2>&1 ;;
        hyprland) cn45-hypr "hl.dsp.focus({ workspace = $index })" workspace "$index" ;;
        *)
            if cn45-has hyprctl && hyprctl version >/dev/null 2>&1; then
                cn45-hypr "hl.dsp.focus({ workspace = $index })" workspace "$index"
            elif cn45-has umbriel && umbriel outputs --json >/dev/null 2>&1; then
                umbriel msg workspace-switch --index "$index" >/dev/null 2>&1
            else
                return 1
            fi
            ;;
    esac
}

# True when the focused/active window is fullscreen.
cn45_compositor_active_fullscreen() {
    local raw="" fs="false"
    case "$(cn45_compositor)" in
        umbriel)
            raw="$(umbriel focused-window --json 2>/dev/null || true)"
            if [[ -n "$raw" ]]; then
                fs="$(jq -r 'if type == "object" then (.fullscreen // false) else false end' <<<"$raw" 2>/dev/null || echo false)"
            fi
            [[ "$fs" == "true" ]]
            ;;
        hyprland)
            raw="$(hyprctl activewindow -j 2>/dev/null || true)"
            if [[ -n "$raw" ]]; then
                fs="$(jq -r '.fullscreen // 0' <<<"$raw" 2>/dev/null || echo 0)"
            fi
            [[ -n "$fs" && "$fs" != "0" && "$fs" != "false" && "$fs" != "null" && "$fs" != "empty" ]]
            ;;
        *)
            if cn45-has hyprctl && hyprctl version >/dev/null 2>&1; then
                hyprctl activewindow -j 2>/dev/null | jq -e '.fullscreen // 0 | . != 0' >/dev/null 2>&1
            elif cn45-has umbriel && umbriel outputs --json >/dev/null 2>&1; then
                umbriel focused-window --json 2>/dev/null | jq -e '.fullscreen == true' >/dev/null 2>&1
            else
                return 1
            fi
            ;;
    esac
}

# cn45_compositor_apply_cursor <theme> [size]
cn45_compositor_apply_cursor() {
    local theme="${1:-}" size="${2:-24}" comp qtheme
    [[ -n "$theme" ]] || return 1
    comp="$(cn45_compositor)"
    case "$comp" in
        umbriel)
            cn45-has umbriel || { cn45-log -e "[COMP] umbriel CLI not found"; return 1; }
            # Runtime config override (valid until the compositor exits).
            qtheme="${theme//\\/\\\\}"; qtheme="${qtheme//\"/\\\"}"
            umbriel config set input.cursor.theme "\"$qtheme\"" >/dev/null || return 1
            umbriel config set input.cursor.size "$size" >/dev/null || return 1
            ;;
        hyprland)
            cn45-has hyprctl || { cn45-log -e "[COMP] hyprctl not found"; return 1; }
            hyprctl setcursor "$theme" "$size" >/dev/null 2>&1 || return 1
            ;;
        *)
            if cn45-has hyprctl && hyprctl version >/dev/null 2>&1; then
                hyprctl setcursor "$theme" "$size" >/dev/null 2>&1
            elif cn45-has umbriel && umbriel outputs --json >/dev/null 2>&1; then
                qtheme="${theme//\\/\\\\}"; qtheme="${qtheme//\"/\\\"}"
                umbriel config set input.cursor.theme "\"$qtheme\"" >/dev/null || return 1
                umbriel config set input.cursor.size "$size" >/dev/null || return 1
            else
                cn45-log -e "[COMP] no running Hyprland or Umbriel session detected"
                return 1
            fi
            ;;
    esac
}

# ------------------------------
# Kill helpers
# ------------------------------

# Close every window in the running compositor, then go back to workspace 1.
# Destructive: asks on a terminal, requires --force when there is none.
_cn45_kill_window() {
    local force=0 count=0 answer="" id
    [[ "${1:-}" == "--force" || "${1:-}" == "-f" ]] && force=1

    cn45-has jq || { cn45-log -e "[KILL] jq not found"; return 1; }
    case "$(cn45_compositor)" in
        umbriel)  cn45-has umbriel  || { cn45-log -e "[KILL] umbriel not found"; return 1; } ;;
        hyprland) cn45-has hyprctl  || { cn45-log -e "[KILL] hyprctl not found"; return 1; } ;;
        *)
            if ! cn45-has hyprctl && ! cn45-has umbriel; then
                cn45-log -e "[KILL] neither hyprctl nor umbriel found"
                return 1
            fi
            ;;
    esac

    if (( ! force )); then
        if [[ -t 0 ]]; then
            read -r -p "Close ALL windows? [y/N] " answer || true
            [[ "$answer" =~ ^[Yy]$ ]] || { cn45-log -i "[KILL] Cancelled"; return 0; }
        else
            cn45-log -e "[KILL] Refusing to close all windows without --force (no terminal)"
            return 1
        fi
    fi

    while IFS= read -r id; do
        [[ -n "$id" ]] || continue
        if cn45_compositor_close_window "$id"; then
            count=$((count + 1))
        else
            cn45-log -w "[KILL] Failed to close window $id"
        fi
    done < <(cn45_compositor_window_ids)

    if (( count == 0 )); then
        cn45-log -w "[KILL] No windows to close"
        return 0
    fi
    cn45-log -i "[KILL] Closed $count window(s)"
    cn45_compositor_focus_workspace 1 || true
}

# Stop an application by exact process name: SIGTERM first, SIGKILL if needed.
# (-x, not -f: with -f the pattern would match this very script's command line.)
_cn45_kill_app() {
    local app="${1:-}" i
    if [[ -z "$app" ]]; then
        cn45-log -w "[KILL] No application specified"
        return 1
    fi
    if (( ${#app} > 15 )); then
        cn45-log -w "[KILL] Name longer than 15 chars will not match with -x, truncating: $app"
        app="${app:0:15}"
    fi
    if ! pgrep -x -- "$app" >/dev/null 2>&1; then
        cn45-log -w "[KILL] Not running: $app"
        return 0
    fi

    cn45-log -i "[KILL] Stopping application: $app"
    pkill -x -- "$app" 2>/dev/null || true
    for i in 1 2 3 4 5 6; do
        sleep 0.5
        if ! pgrep -x -- "$app" >/dev/null 2>&1; then
            cn45-log -s "[KILL] Application stopped: $app"
            return 0
        fi
    done

    cn45-log -w "[KILL] App still running, forcing kill: $app"
    pkill -9 -x -- "$app" 2>/dev/null || true
    sleep 0.5
    if pgrep -x -- "$app" >/dev/null 2>&1; then
        cn45-log -e "[KILL] Failed to fully terminate: $app"
        return 1
    fi
    cn45-log -s "[KILL] Application fully terminated: $app"
}

cn45-kill() {
    case "${1:-}" in
        --window|-w) shift; _cn45_kill_window "$@" ;;
        --app|-a)    shift; _cn45_kill_app "$@" ;;
        -h|--help|"") cn45-log -i "[KILL] Usage: cn45-kill <--window|-w> [--force] | <--app|-a> <name>" ;;
        *) cn45-log -w "[KILL] Unknown option: $1"; return 1 ;;
    esac
}

# ------------------------------
# Monitor detection
# ------------------------------
# First monitor name, or HDMI-A-1 when it cannot be detected.
detect_monitor() {
    local name="" comp
    comp="$(cn45_compositor)"
    if [[ "$comp" == umbriel ]] && cn45-has umbriel && cn45-has jq; then
        name="$(umbriel outputs --json 2>/dev/null \
            | jq -r '([.[] | select(.enabled == true and .focused == true)][0].name) // ([.[] | select(.enabled == true)][0].name) // (.[0].name) // empty' 2>/dev/null || true)"
    elif [[ "$comp" == hyprland ]] && cn45-has hyprctl && cn45-has jq; then
        name="$(hyprctl monitors -j 2>/dev/null | jq -r '.[0].name // empty' 2>/dev/null || true)"
    fi
    if [[ -z "$name" ]] && cn45-has umbriel && cn45-has jq; then
        name="$(umbriel outputs --json 2>/dev/null \
            | jq -r '([.[] | select(.enabled == true and .focused == true)][0].name) // ([.[] | select(.enabled == true)][0].name) // (.[0].name) // empty' 2>/dev/null || true)"
    fi
    if [[ -z "$name" ]] && cn45-has hyprctl && cn45-has jq; then
        name="$(hyprctl monitors -j 2>/dev/null | jq -r '.[0].name // empty' 2>/dev/null || true)"
    fi
    printf '%s\n' "${name:-HDMI-A-1}"
}

# ------------------------------
# Noctalia helpers
# ------------------------------
_n_bin() {
    local bin
    bin="$(command -v "$NOCTALIA_BIN" 2>/dev/null)" || {
        cn45-log -e "[NOCT] '$NOCTALIA_BIN' not found in PATH"
        return 127
    }
    printf '%s\n' "$bin"
}

# Run a subcommand as a systemd unit through cn45 run (for long-lived / GUI things).
_n_run() {
    local sub="${1:-}"
    shift || true
    local bin rc=0
    bin="$(_n_bin)" || return $?

    if cn45-has "$PREFIX"; then
        "$PREFIX" run -s "$NOCT_SLICE" -t "$NOCT_UNIT_TYPE" \
            -a "noctalia-${sub}" -d "noctalia ${sub}" \
            -- "$bin" "$sub" "$@" || rc=$?
    else
        cn45-log -w "[NOCT] '$PREFIX' not found, running directly"
        "$bin" "$sub" "$@" || rc=$?
    fi
    (( rc == 0 )) || cn45-log -e "[NOCT] '$sub' failed with exit code $rc"
    return "$rc"
}

_n_req() {
    local sub="$1" usage="$2" value="${3:-}"
    if [[ -z "$value" ]]; then
        cn45-log -w "[NOCT] Usage: noct $sub $usage"
        return 1
    fi
}

# IPC messages are short and latency-sensitive (volume, brightness, panels):
# call the binary directly instead of spawning a systemd scope for every key press.
_n_msg() {
    _n_req msg "<command>" "${1:-}" || return 1
    local bin rc=0
    bin="$(_n_bin)" || return $?
    "$bin" msg "$@" || rc=$?
    (( rc == 0 )) || cn45-log -e "[NOCT] msg '$*' failed with exit code $rc"
    return "$rc"
}

_n_comp()  { _n_req completions   "<shell>"   "${1:-}" || return 1; _n_run completions "$@"; }
_n_conf()  { _n_req config        "<command>" "${1:-}" || return 1; _n_run config "$@"; }
_n_dmenu() { _n_run dmenu "$@"; }
_n_ff()    { _n_req firefox-theme "<action>"  "${1:-}" || return 1; _n_run firefox-theme "$@"; }
_n_plug()  { _n_req plugins       "<command>" "${1:-}" || return 1; _n_run plugins "$@"; }

_n_theme() {
    local first="${1:-}"
    if [[ -n "$first" && "$first" != -* && ! -f "$first" ]]; then
        cn45-log -e "[NOCT] Image not found: $first"
        return 1
    fi
    _n_run theme "$@"
}

noct() {
    local sub="${1:-}"
    shift || true
    case "$sub" in
        -cp|--completions|completions)    _n_comp  "$@" ;;
        -cf|--config|config)              _n_conf  "$@" ;;
        -d|--dmenu|dmenu)                 _n_dmenu "$@" ;;
        -f|--firefox-theme|firefox-theme) _n_ff    "$@" ;;
        -m|--msg|msg)                     _n_msg   "$@" ;;
        -p|--plugins|plugins)             _n_plug  "$@" ;;
        -t|--theme|theme)                 _n_theme "$@" ;;
        ""|-h|--help|help)
            cn45-log -i "[NOCT] Usage: noct <completions|config|dmenu|firefox-theme|msg|plugins|theme> [args...]"
            ;;
        *)
            cn45-log -w "[NOCT] Unknown option: $sub"
            return 1
            ;;
    esac
}

# ------------------------------
# Direct execution entry point (only defined functions, never arbitrary commands)
#   ./cn45-core.sh cn45-log -i "hello"
# ------------------------------
if (( ! _CN45_SOURCED )); then
    if (( $# == 0 )); then
        printf '%s\n' "Usage: ${BASH_SOURCE[0]##*/} <function> [args...]  (or source this file)" >&2
        exit 2
    fi

 if ! declare -F -- "$1" >/dev/null 2>&1; then
        cn45-log -e "Unknown function: $1"
        exit 2
    fi
    "$@"
fi
