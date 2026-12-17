#!/usr/bin/env bash
# =============================================================================
# CN45 Doctor: checks that the engine's dependencies and config are healthy
# https://github.com/Suparman45
# =============================================================================

if [[ -n "${_CN45_DOCTOR_LOADED:-}" ]]; then
    return 0
fi
_CN45_DOCTOR_LOADED=1

cn45_doctor_main() {
    local ok=0 warn=0 fail=0 c
    local G="\033[1;32m" Y="\033[1;33m" R="\033[1;31m" D="\033[2m" N="\033[0m"
    [[ -t 1 && -z "${NO_COLOR:-}" ]] || { G=""; Y=""; R=""; D=""; N=""; }

    _d_ok()   { printf "  ${G}✓${N} %s\n" "$1"; ok=$((ok + 1)); }
    _d_warn() { printf "  ${Y}!${N} %s ${D}%s${N}\n" "$1" "${2:-}"; warn=$((warn + 1)); }
    _d_fail() { printf "  ${R}✗${N} %s ${D}%s${N}\n" "$1" "${2:-}"; fail=$((fail + 1)); }
    _d_head() { printf "\n%s\n" "$1"; }

    _d_cmd() { # <required|optional> <command> <what it is for>
        if cn45-has "$2"; then _d_ok "$2"
        elif [[ "$1" == required ]]; then _d_fail "$2" "$3"
        else _d_warn "$2" "$3"
        fi
    }

    printf "cn45 %s: doctor\n" "$CN45_VERSION"

    _d_head "Core (required)"
    _d_cmd required hyprctl             "Hyprland control"
    _d_cmd required jq                  "JSON parsing"
    _d_cmd required noctalia            "shell: bar, launcher, OSD, notifications"
    _d_cmd required app2unit            "launches apps as systemd units"
    _d_cmd required systemctl           "user services"
    _d_cmd required dbus-update-activation-environment "session environment"
    _d_cmd required gsettings           "GTK theme and dark mode"

    _d_head "Session helpers (optional)"
    for c in uwsm fcitx5 wl-copy; do
        _d_cmd optional "$c" "used by autorun"
    done

    _d_head "Media & controls (optional)"
    for c in brightnessctl ddcutil wpctl powerprofilesctl; do
        _d_cmd optional "$c" "volume / brightness / profiles"
    done

    _d_head "GTK / Qt / Kvantum themes"
    for c in fish fastfetch kitty alacritty; do _d_cmd optional "$c" "terminal"; done
    for c in qt6ct qt5ct kvantummanager nwg-look; do _d_cmd optional "$c" "application theming"; done
    for c in "$XDG_CONFIG_HOME/qt6ct/colors/noctalia.conf" "$XDG_CONFIG_HOME/Kvantum/Noctalia/Noctalia.kvconfig"; do
        if [[ -f "$c" ]]; then _d_ok "${c#"$HOME"/}"
        else _d_warn "${c#"$HOME"/}" "not created yet: run noctalia msg templates-apply"; fi
    done

    _d_head "Apps (optional)"
    for c in "${CN45_TERM:-kitty}" "${CN45_BROWSER:-firefox}" "${CN45_EDITOR_GUI:-kate}" \
             "${CN45_FILEMAN:-thunar}" "${CN45_MAIL:-thunderbird}" "${APP_TERM:-alacritty}" micro; do
        _d_cmd optional "$c" "launcher target"
    done

    _d_head "Arch maintenance (optional)"
    _d_cmd optional checkupdates "update counter (pacman-contrib)"
    _d_cmd optional flock        "log locking"

    _d_head "Layout"
    local f
    for f in lib/cn45-core.sh lib/cn45-run.sh lib/cn45-ctrl.sh lib/cn45-look.sh \
             hypr/land.lua hypr/loader.lua hypr/cn45.lua; do
        if [[ -r "$CN45_DATA_DIR/$f" ]]; then _d_ok "$f"; else _d_fail "$f" "missing in $CN45_DATA_DIR"; fi
    done
    case ":$PATH:" in
        *":$HOME/.local/bin:"*) _d_ok "~/.local/bin is in PATH" ;;
        *) _d_fail "~/.local/bin is not in PATH" "Hyprland keybinds call cn45 from there" ;;
    esac
    if [[ -w "$CN45_STATE_DIR" ]]; then _d_ok "state dir writable ($CN45_STATE_DIR)"; else _d_fail "state dir not writable" "$CN45_STATE_DIR"; fi
    if [[ -d "$WALL_DIR" ]]; then _d_ok "wallpapers: $WALL_DIR"; else _d_warn "wallpaper dir missing" "$WALL_DIR"; fi

    _d_head "Runtime"
    if cn45-has hyprctl && hyprctl version >/dev/null 2>&1; then
        _d_ok "Hyprland running ($(hyprctl version -j 2>/dev/null | jq -r '.tag // .version // "?"' 2>/dev/null))"
        local errs
        errs="$(hyprctl configerrors 2>/dev/null || true)"
        if [[ -z "${errs//[[:space:]]/}" ]]; then _d_ok "no config errors"; else _d_fail "Hyprland reports config errors" ""; printf '%s\n' "$errs" | sed 's/^/      /'; fi
    else
        _d_warn "Hyprland is not running" "(skipping live checks)"
    fi
    if pgrep -x noctalia >/dev/null 2>&1; then _d_ok "noctalia running"; else _d_warn "noctalia not running" "run: cn45 ctrl --refresh"; fi
    if [[ -f "$CN45_STATE_DIR/gamemode.state" ]]; then _d_warn "gamemode is ON" "(cn45 ctrl --gamemode off)"; fi

    printf "\n%s ok, %s warnings, %s failed\n" "$ok" "$warn" "$fail"
    (( fail == 0 ))
}
