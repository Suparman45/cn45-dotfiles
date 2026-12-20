#!/usr/bin/env bash
# =============================================================================
# CN45 Look: wallpaper & screenshot, 100% native Noctalia
# https://github.com/Suparman45
# =============================================================================

if [[ -n "${_CN45_LOOK_LOADED:-}" ]]; then return 0; fi
_CN45_LOOK_LOADED=1

WALLPAPER_DIR="${WALL_DIR:-$HOME/Pictures/wallpapers}"
SAVE_DIR="${SSHOT_DIR:-$HOME/Pictures/Screenshots}"

_look_err() { cn45-log -e "$*"; }

_look_ipc() {
    local out
    if ! out="$(noct -m "$@" 2>&1)"; then
        _look_err "noct -m $* failed: $out"
        cn45-notify "Noctalia failed" "$*: $out" 4000
        return 1
    fi
    [[ -z "$out" ]] || printf '%s\n' "$out"
}

set_wallpaper() {
    local img="${1:-}"
    if [[ "$img" == "~/"* ]]; then
        img="$HOME/${img#\~/}"
    fi
    if [[ -z "$img" || ( "$img" != color:* && ! -f "$img" ) ]]; then
        _look_err "Wallpaper not found: ${img:-<empty>}"
        return 1
    fi
    [[ "$img" == color:* ]] || img="$(readlink -f -- "$img")"
    _look_ipc wallpaper-set "$img"
}

cn45_look_main() {
    local flag="${1:-}" target="${2:-}"
    mkdir -p "$WALLPAPER_DIR" "$SAVE_DIR"

    case "$flag" in
        -w)
            case "$target" in
                random)  _look_ipc wallpaper-random ;;
                next)    _look_ipc wallpaper-next ;;
                prev)    _look_ipc wallpaper-previous ;;
                get)     _look_ipc wallpaper-get ;;
                set)     set_wallpaper "${3:-}" ;;
                gallery) _look_ipc panel-toggle wallpaper ;;
                *)       _look_err "Usage: -w random|next|prev|get|set <img>|gallery"; return 1 ;;
            esac ;;
        -s)
            # folder, filename & clipboard are configured in ~/.config/noctalia/config.toml
            case "$target" in
                area)   _look_ipc screenshot-region --no-annotate ;;
                edit)   _look_ipc screenshot-region --annotate ;;
                window) _look_ipc screenshot-window ;;
                full)   _look_ipc screenshot-fullscreen ;;
                all)    _look_ipc screenshot-fullscreen all ;;
                draw)   _look_ipc annotate ;;
                color)  _look_ipc color-pick ;;
                *)      _look_err "Usage: -s area|edit|window|full|all|draw|color"; return 1 ;;
            esac ;;
        --menu) _look_ipc panel-toggle control-center ;;
        *) _look_err "Usage: cn45 look -w|-s <target> | --menu"; return 1 ;;
    esac
}
