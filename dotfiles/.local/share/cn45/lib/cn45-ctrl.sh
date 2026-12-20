#!/usr/bin/env bash
# =============================================================================
# CN45 Control (Noctalia): power, volume, brightness, gamemode, maintenance
# https://github.com/Suparman45
# =============================================================================

if [[ -n "${_CN45_CTRL_LOADED:-}" ]]; then
    return 0
fi
_CN45_CTRL_LOADED=1

# shellcheck source=/dev/null
source "$CN45_LIB_DIR/cn45-run.sh"

# ----------------------------------------------------------
# Config (all overridable from the environment)
# ----------------------------------------------------------
APP_TERM="${APP_TERM:-alacritty}"
APP_BAR="${APP_BAR:-noctalia}"
CMD_PANEL="${CN45_CMD_PANEL:-control-center}"   # panel opened by SUPER+C (--cmd)
GAMEMODE_STATE="$CN45_STATE_DIR/gamemode.state" # read by hypr/configs/gamemode.lua too

TH_YELLOW=10
TH_RED=30
UPD_ICON="󰏗"

mkdir -p "$CN45_STATE_DIR"

# ----------------------------------------------------------
# Output helpers
# ----------------------------------------------------------
GREEN="\033[1;32m"; YELLOW="\033[1;33m"; RED="\033[1;31m"
CYAN="\033[1;36m";  NC="\033[0m"

info()    { echo -e "${CYAN}[INFO]${NC} $*"; }
success() { echo -e "${GREEN}[OK]${NC}   $*"; }
warn()    { echo -e "${YELLOW}[WARN]${NC} $*"; }
err()     { echo -e "${RED}[ERR]${NC}  $*" >&2; }

confirm() {
    echo -ne "${YELLOW}?${NC} $1 (y/N): "
    local ans
    read -r ans
    [[ "$ans" =~ ^[Yy]$ ]]
}

is_root() { [ "$(id -u)" -eq 0 ]; }

_ctl_notify() { cn45-notify "$1" "" "${2:-2000}"; }

# ==========================================================
# REFRESH
# ==========================================================
# Restarts the shell and reloads the compositor (Hyprland or Umbriel). It no
# longer closes your windows: a refresh must be safe to hit at any time.
run_refresh() {
    info "Refreshing session..."
    cn45-kill --app "$APP_BAR" || true
    sleep 0.5
    cn45_compositor_reload || true
    cn45_run_start ctrl-need-start    # re-applies cursor and relaunches Noctalia
}

# ==========================================================
# POWER
# ==========================================================
power_menu() { noct -m panel-toggle session; }

power_lock() {
    cn45-log -w "Locking screen..."
    noct -m session lock
}

power_sleep() {
    cn45-log -w "Suspending system..."
    noct -m session suspend 2>/dev/null || {
        power_lock
        sleep 1
        systemctl suspend
    }
}

# --force: these run from keybinds, where there is no terminal to confirm on.
power_off() {
    cn45-log -w "Shutting down..."
    cn45-kill --window --force || true
    noct -m session shutdown || systemctl poweroff
}

power_reboot() {
    cn45-log -w "Rebooting system..."
    cn45-kill --window --force || true
    noct -m session reboot || systemctl reboot
}

power_freeze() {
    cn45-log -w "Hibernating system..."
    cn45-kill --window --force || true
    noct -m session lock-and-suspend || systemctl hibernate
}

power_exit() {
    cn45-log -w "Logging out..."
    cn45-kill --window --force || true
    if cn45-has uwsm && uwsm check is-active &>/dev/null; then
        noct -m session logout || true
        uwsm stop
    else
        case "$(cn45_compositor)" in
            umbriel)
                if cn45-has umbriel; then
                    umbriel msg session-quit skip-confirmation || true
                else
                    cn45-log -e "[CTRL] umbriel CLI not found"
                    return 1
                fi
                ;;
            hyprland)
                cn45-hypr 'hl.dsp.exit()' exit || noct -m session logout || true
                ;;
            *)
                if cn45-has hyprctl && hyprctl version >/dev/null 2>&1; then
                    cn45-hypr 'hl.dsp.exit()' exit || true
                elif cn45-has umbriel && umbriel outputs --json >/dev/null 2>&1; then
                    umbriel msg session-quit skip-confirmation || true
                else
                    cn45-log -e "[CTRL] no running Hyprland or Umbriel session detected"
                    return 1
                fi
                ;;
        esac
    fi
}

# ----------------------------------------------------------
# Power profile
# ----------------------------------------------------------
_current_profile() { powerprofilesctl get 2>/dev/null; }

_apply_profile() { # <profile> <icon> <label>
    local profile="$1" icon="$2" label="$3"

    if ! noct -m power-set "$profile" 2>/dev/null; then
        # Noctalia IPC unavailable: go straight to power-profiles-daemon
        if ! { cn45-has powerprofilesctl && powerprofilesctl set "$profile"; }; then
            cn45-log -e "Failed to set power profile: $profile"
            return 1
        fi
    fi
    _PROFILE_APPLIED="$profile"
    cn45-log -s "$icon $label"
}

profile_set() {
    local cmd current
    _PROFILE_APPLIED=""
    cmd="$(tr '[:upper:]' '[:lower:]' <<<"${1:-status}")"

    case "$cmd" in
        performance)       _apply_profile performance "⚡" "Power profile: performance" ;;
        balanced)          _apply_profile balanced    "⚖️" "Power profile: balanced" ;;
        power-saver|saver) _apply_profile power-saver "🔋" "Power profile: power-saver" ;;
        toggle)
            current="$(_current_profile)"
            case "$current" in
                performance) _apply_profile balanced    "⚖️" "Switched to balanced" ;;
                balanced)    _apply_profile power-saver "🔋" "Switched to power-saver" ;;
                *)           _apply_profile performance "⚡" "Switched to performance" ;;
            esac
            ;;
        auto)
            if [[ "$(cat /sys/class/power_supply/AC/online 2>/dev/null || echo 1)" == "1" ]]; then
                _apply_profile performance "⚡" "Auto: AC connected → performance"
            else
                _apply_profile power-saver "🔋" "Auto: on battery → power-saver"
            fi
            ;;
        status)
            cn45-log -s "📊 Current power profile: $(_current_profile)"
            return 0
            ;;
        *)
            err "Usage: profile_set {performance|balanced|power-saver|toggle|auto|status}"
            return 1
            ;;
    esac

    if [[ -n "$_PROFILE_APPLIED" ]]; then
        _ctl_notify "⚙️ Mode: $_PROFILE_APPLIED" 3000
    fi
    return 0
}

# ==========================================================
# BRIGHTNESS / VOLUME / MEDIA (all via Noctalia, automatic OSD)
# ==========================================================
brightness_inc() { noct -m brightness-up; }
brightness_dec() { noct -m brightness-down; }
brightness_set() { noct -m brightness-set "${1:?value 1-100}"; }

brightness_get() {
    cn45-has brightnessctl || { err "brightnessctl not found"; return 1; }
    brightnessctl -m -c backlight | awk -F, 'NR==1 {gsub("%","",$4); print $4}'
}

volume_inc()    { noct -m volume-up; }
volume_dec()    { noct -m volume-down; }
volume_set()    { noct -m volume-set "${1:?value 1-100}"; }
volume_toggle() { noct -m volume-mute; }
mic_inc()       { noct -m mic-volume-up; }
mic_dec()       { noct -m mic-volume-down; }
mic_toggle()    { noct -m mic-mute; }

_wpctl_get() { # <wpctl target>; percent, or "muted"
    local out
    out="$(wpctl get-volume "$1" 2>/dev/null)" || return 1
    [[ "$out" == *MUTED* ]] && { echo "muted"; return; }
    awk '{printf "%d\n", $2 * 100}' <<<"$out"
}
volume_get() { _wpctl_get @DEFAULT_AUDIO_SINK@; }
mic_get()    { _wpctl_get @DEFAULT_AUDIO_SOURCE@; }

# ==========================================================
# SYSTEM UPDATES
# ==========================================================
detect_helper() {
    if   cn45-has paru; then echo paru
    elif cn45-has yay;  then echo yay
    else echo pacman
    fi
}

# JSON for a bar widget
get_sys_json() {
    local total=0 class="green"
    if cn45-has checkupdates; then
        total="$(checkupdates 2>/dev/null | wc -l)"
    fi
    (( total >= TH_YELLOW )) && class="yellow"
    (( total >= TH_RED ))    && class="red"

    printf '{ "text": "%s %d", "class": "%s", "tooltip": "System updates: %d" }\n' \
        "$UPD_ICON" "$total" "$class" "$total"
    return 0
}

get_sys_update() {
    local pm lock="/var/lib/pacman/db.lck" waited=0
    pm="$(detect_helper)"

    while [[ -f "$lock" ]]; do
        (( waited++ >= 60 )) && { err "pacman database is locked (see: cn45 ctrl --optimize)"; return 1; }
        sleep 1
    done

    # AUR helpers (paru/yay) must not be run through sudo
    if [[ "$pm" == "pacman" ]]; then
        _cn45_launch -s a "$APP_TERM" -e sudo pacman -Syu
    else
        _cn45_launch -s a "$APP_TERM" -e "$pm" -Syu
    fi
}

# ==========================================================
# BARS (hide/show bar & dock)
# ==========================================================
bars_hide() { noct -m bar-hide; noct -m dock-hide; }
bars_show() { noct -m bar-show; noct -m dock-show; }

# auto: follow the active window's fullscreen state
bars_auto() {
    sleep 0.1   # give the compositor time to finish toggling fullscreen
    if cn45_compositor_active_fullscreen; then bars_hide; else bars_show; fi
}

# Toggle fullscreen on the focused window, then sync the bar & dock
# (mirrors the Hyprland Lua binding in either compositor).
run_fullscreen() {
    case "$(cn45_compositor)" in
        umbriel)
            cn45-has umbriel || { err "umbriel CLI not found"; return 1; }
            umbriel msg window-toggle-fullscreen >/dev/null || return 1
            ;;
        hyprland)
            cn45-hypr 'hl.dsp.window.fullscreen()' fullscreen 0 || return 1
            ;;
        *)
            if cn45-has umbriel && umbriel outputs --json >/dev/null 2>&1; then
                umbriel msg window-toggle-fullscreen >/dev/null || return 1
            elif cn45-has hyprctl && hyprctl version >/dev/null 2>&1; then
                cn45-hypr 'hl.dsp.window.fullscreen()' fullscreen 0 || return 1
            else
                err "No running Hyprland or Umbriel session detected"
                return 1
            fi
            ;;
    esac
    bars_auto
}

# ==========================================================
# GAMEMODE
# ==========================================================
# The state file is the single source of truth. hypr/configs/gamemode.lua reads it on
# every (re)load and strips blur/shadow/animations/gaps/transparency. For Umbriel we
# generate a TOML override included after the base/window rules (and before Noctalia
# colors) by ~/.config/umbriel/config.toml. Turning the mode on or off is just "flip
# the files + compositor reload". It works the same from a keybind, a bar widget or a
# terminal, and needs no legacy `hyprctl keyword` calls.
GAMEMODE_UMBRIEL_TOML="$CN45_STATE_DIR/umbriel-gamemode.toml"

_gamemode_write_umbriel() { # <1=on|0=off>
    if (( $1 )); then
        cat > "$GAMEMODE_UMBRIEL_TOML" <<'TOML'
# Generated by `cn45 ctrl --gamemode on`. Included by ~/.config/umbriel/config.toml
# after the base/window rules; later rules below still win for the same keys.
[animation]
enabled = false

[appearance]
border_width = 1
outer_border_width = 0
corner_radius = 0
drag_opacity = 1.0
opaque_fullscreen = true

[layout]
gap = 0

[appearance.blur]
enabled = false

[appearance.shadow]
enabled = false

# Force every window opaque and flat while gamemode is on.
[[window_rule]]
opacity = 1.0
blur = false
shadow = false

# Strip blur from panels and popups too.
[[layer_rule]]
blur = false
TOML
        chmod 600 "$GAMEMODE_UMBRIEL_TOML" 2>/dev/null || true
    else
        rm -f -- "$GAMEMODE_UMBRIEL_TOML"
    fi
}

_gamemode_on() {
    echo 1 > "$GAMEMODE_STATE"
    _gamemode_write_umbriel 1
    cn45_compositor_reload || cn45-log -w "[CTRL] config reload failed"
    profile_set performance || true
    _ctl_notify "⚡ Gamemode Enabled"
}

_gamemode_off() {
    rm -f "$GAMEMODE_STATE"
    _gamemode_write_umbriel 0
    cn45_compositor_reload || cn45-log -w "[CTRL] config reload failed"
    profile_set balanced || true
    _ctl_notify "⚖️ Gamemode Disabled"
}

run_gamemode() {
    case "${1:-toggle}" in
        on)     _gamemode_on ;;
        off)    _gamemode_off ;;
        status) [[ -f "$GAMEMODE_STATE" ]] && echo on || echo off ;;
        toggle|"") if [[ -f "$GAMEMODE_STATE" ]]; then _gamemode_off; else _gamemode_on; fi ;;
        *) err "Usage: --gamemode {toggle|on|off|status}"; return 1 ;;
    esac
}

# ==========================================================
# PANEL NOCTALIA
# ==========================================================
run_clip()  { noct -m panel-toggle clipboard; }
run_cmd()   { noct -m panel-toggle "$CMD_PANEL"; }
run_night() { noct -m nightlight-toggle; }

# ==========================================================
# PACMAN CLEANER
# ==========================================================
DRY_RUN=0
SUDO=""; is_root || SUDO="sudo"

run() { # run a command, or only print it in dry-run mode
    if (( DRY_RUN )); then info "[dry-run] $*"; else "$@"; fi
}

fix_pacman_lock() {
    local lock="/var/lib/pacman/db.lck"
    if [[ ! -f "$lock" ]]; then
        success "No pacman DB lock found."
        return 0
    fi
    info "Pacman DB lock detected."
    if pgrep -x pacman >/dev/null || pgrep -x pamac >/dev/null; then
        warn "pacman/pamac is still running, it may be working."
    fi
    if confirm "Kill pacman/pamac & remove lock?"; then
        $SUDO pkill -9 -x pacman 2>/dev/null || true
        $SUDO pkill -9 -x pamac  2>/dev/null || true
        $SUDO rm -f "$lock"
        success "Pacman DB lock removed."
    else
        info "Skipped."
    fi
}

# mode: normal | aggressive | journal | full
run_cleaner() {
    local mode="$1" cache="/var/cache/pacman/pkg"
    local -a orphans

    info "Starting cleaning process (mode: $mode)..."
    fix_pacman_lock

    case "$mode" in
        aggressive)
            info "Removing ALL pacman cache..."
            run $SUDO pacman -Scc --noconfirm &>/dev/null
            ;;
        normal|full)
            info "Removing cache older than 30 days..."
            run $SUDO find "$cache" -type f -mtime +30 -delete
            ;;
    esac

    if [[ "$mode" != "journal" ]]; then
        info "Removing orphan packages..."
        mapfile -t orphans < <(pacman -Qtdq 2>/dev/null)
        if (( ${#orphans[@]} )); then
            run $SUDO pacman -Rns --noconfirm "${orphans[@]}" &>/dev/null
        else
            info "No orphans found."
        fi
    fi

    if [[ "$mode" == "journal" || "$mode" == "full" ]]; then
        info "Cleaning systemd journal..."
        run $SUDO journalctl --vacuum-size=200M --vacuum-time=7d &>/dev/null
    fi

    info "Verifying package integrity..."
    pacman -Qkq 2>/dev/null | head -n 20 || true

    success "Cleaning completed!"
    echo -e "Pacman log: ${CYAN}/var/log/pacman.log${NC}"
}

run_optimize_inner() {
    local option
    while true; do
        clear
        echo -e "${GREEN}=== PACMAN MAINTENANCE TOOL ===${NC}\n"
        echo "1) Dry-run (show what full clean would do)"
        echo "2) Normal clean (cache > 30 days + orphans)"
        echo "3) Aggressive clean (remove ALL pacman cache)"
        echo "4) Clean systemd journal"
        echo "5) Full clean (all features)"
        echo "6) Fix pacman DB lock"
        echo "0) Exit"
        echo ""
        echo -n "Choose an option: "
        read -r option

        case "$option" in
            0|"") return 0 ;;
            1) DRY_RUN=1; run_cleaner full; DRY_RUN=0 ;;
            2) run_cleaner normal ;;
            3) if confirm "Delete ALL pacman cache?"; then run_cleaner aggressive; fi ;;
            4) run_cleaner journal ;;
            5) if confirm "Run full clean?"; then run_cleaner full; fi ;;
            6) fix_pacman_lock ;;
            *) warn "Invalid option." ;;
        esac

        echo ""
        read -rp "Press ENTER to return to the menu..."
    done
}

# Open the menu in a terminal (toggle: close it when it is already open)
run_optimize() {
    if pgrep -x "$APP_TERM" >/dev/null; then
        cn45-kill --app "$APP_TERM"
    else
        _cn45_launch -s a "$APP_TERM" -e "$PREFIX" ctrl --optimize-inner
    fi
}

# ==========================================================
# DISPATCHER (called by bin/cn45 ctrl)
# ==========================================================
cn45_ctrl_main() {
    local flag="${1:-}" target="${2:-}"

    case "$flag" in
        --refresh)           run_refresh ;;
        --fullscreen)        run_fullscreen ;;
        --gamemode|--gamod)  run_gamemode "$target" ;;
        --optimize)          run_optimize ;;
        --optimize-inner)    run_optimize_inner ;;
        --clip)              run_clip ;;
        --cmd)               run_cmd ;;
        --night)             run_night ;;
        --version)           echo "cn45 $CN45_VERSION" ;;

        --bars)
            case "$target" in
                hide)    bars_hide ;;
                show)    bars_show ;;
                auto|"") bars_auto ;;
                *)       err "Usage: --bars {hide|show|auto}"; return 1 ;;
            esac
            ;;

        --upd)
            case "$target" in
                sys)  get_sys_update ;;
                json) get_sys_json ;;
                *)    err "Usage: --upd {sys|json}"; return 1 ;;
            esac
            ;;

        --brightness|-b)
            case "$target" in
                inc)     brightness_inc ;;
                dec)     brightness_dec ;;
                get|"")  brightness_get ;;
                set)     brightness_set "${3:-}" ;;
                *)       err "Usage: --brightness {inc|dec|get|set <value>}"; return 1 ;;
            esac
            ;;

        --volume|-v)
            case "$target" in
                inc)                     volume_inc ;;
                dec)                     volume_dec ;;
                toggle)                  volume_toggle ;;
                set)                     volume_set "${3:-}" ;;
                mic-inc)                 mic_inc ;;
                mic-dec)                 mic_dec ;;
                mic-toggle|toggle-mic)   mic_toggle ;;
                get|"")                  volume_get ;;
                get-mic)                 mic_get ;;
                *) err "Usage: --volume {inc|dec|toggle|set <value>|mic-inc|mic-dec|mic-toggle|get|get-mic}"; return 1 ;;
            esac
            ;;

        --power|-p)
            case "$target" in
                menu)         power_menu ;;
                lock)         power_lock ;;
                sleep)        power_sleep ;;
                off)          power_off ;;
                reboot)       power_reboot ;;
                freeze)       power_freeze ;;
                exit)         power_exit ;;
                prof-faster)  profile_set performance ;;
                prof-balance) profile_set balanced ;;
                prof-saver)   profile_set power-saver ;;
                prof-toggle)  profile_set toggle ;;
                prof-auto)    profile_set auto ;;
                prof-status)  profile_set status ;;
                *) cn45-log -e "Unknown power option: '$target' 🗿"; return 1 ;;
            esac
            ;;

        *)
            cn45-log -e "Unknown flag: '${flag:-<empty>}' 🗿"
            return 1
            ;;
    esac
}
