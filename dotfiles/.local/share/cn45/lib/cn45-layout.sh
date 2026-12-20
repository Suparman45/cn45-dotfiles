#!/usr/bin/env bash
# =============================================================================
# CN45 Layout: native layout switcher + Noctalia toast
# Hyprland: dwindle | master | scrolling | monocle
# Umbriel : scrolling | dwindle | master | stacking
# https://github.com/Suparman45
# =============================================================================

if [[ -n "${_CN45_LAYOUT_LOADED:-}" ]]; then return 0; fi
_CN45_LAYOUT_LOADED=1

_layout_label() {
    case "$1" in
        dwindle)   printf 'Dwindle' ;;
        master)    printf 'Master' ;;
        scrolling) printf 'Scrolling' ;;
        monocle)   printf 'Monocle' ;;
        stacking)  printf 'Stacking' ;;
        *)         printf '%s' "${1:-Layout}" ;;
    esac
}

_layout_desc() {
    case "$1" in
        dwindle)   printf 'Split otomatis (BSP)' ;;
        master)    printf 'Master + stack' ;;
        scrolling) printf 'Strip kolom horizontal' ;;
        monocle)   printf 'Satu jendela penuh' ;;
        stacking)  printf 'Jendela bebas bertumpuk' ;;
        *)         printf 'Layout native' ;;
    esac
}

# Tabler/Noctalia glyph names (see /usr/share/noctalia/assets/fonts/tabler.json)
_layout_icon() {
    case "$1" in
        dwindle)   printf 'layout-grid' ;;
        master)    printf 'layout-sidebar-right' ;;
        scrolling) printf 'layout-columns' ;;
        monocle)   printf 'window-maximize' ;;
        stacking)  printf 'stack-2' ;;
        *)         printf 'layout' ;;
    esac
}

_layout_order() {
    case "${1:-$(cn45_compositor)}" in
        umbriel)  printf 'dwindle master scrolling stacking\n' ;;
        hyprland) printf 'dwindle master scrolling monocle\n' ;;
        *)        printf 'dwindle master scrolling monocle\n' ;;
    esac
}

_layout_valid() {
    case "$1:$2" in
        umbriel:scrolling|umbriel:dwindle|umbriel:master|umbriel:stacking) return 0 ;;
        hyprland:dwindle|hyprland:master|hyprland:scrolling|hyprland:monocle) return 0 ;;
        *) return 1 ;;
    esac
}

_layout_current_umbriel() {
    local line mode=""
    if cn45-has umbriel; then
        line="$(umbriel workspaces 2>/dev/null | awk '/\(focused\)/ { print; exit }' || true)"
        [[ -n "$line" ]] || line="$(umbriel workspaces 2>/dev/null | head -n 1 || true)"
        if [[ "$line" =~ \[([a-z]+)\] ]]; then
            mode="${BASH_REMATCH[1]}"
        fi
    fi
    printf '%s\n' "$mode"
}

_layout_current_hyprland() {
    local mode=""
    if cn45-has hyprctl; then
        if cn45-has jq; then
            mode="$(hyprctl activeworkspace -j 2>/dev/null | jq -r '.tiledLayout // empty' 2>/dev/null || true)"
        fi
        if [[ -z "$mode" ]]; then
            mode="$(hyprctl getoption general:layout 2>/dev/null | awk '/^str:/ { print $2; exit }' || true)"
        fi
    fi
    printf '%s\n' "$mode"
}

_layout_current() {
    case "$1" in
        umbriel)  _layout_current_umbriel ;;
        hyprland) _layout_current_hyprland ;;
        *)        printf '\n' ;;
    esac
}

_layout_next() {
    local comp="$1" cur="$2" order name nxt="" found=0
    order="$(_layout_order "$comp")"
    for name in $order; do
        if (( found )); then nxt="$name"; break; fi
        if [[ "$name" == "$cur" ]]; then found=1; fi
    done
    if [[ -z "$nxt" ]]; then
        read -r nxt _ <<< "$order"
    fi
    printf '%s\n' "$nxt"
}

_layout_apply_umbriel() {
    cn45-has umbriel || { cn45-log -e "[LAYOUT] umbriel tidak ditemukan"; return 1; }
    local out
    out="$(umbriel msg workspace-set-layout "$1" 2>&1)" || {
        cn45-log -e "[LAYOUT] umbriel workspace-set-layout $1 gagal: $out"
        return 1
    }
    return 0
}

_layout_apply_hyprland() {
    cn45-has hyprctl || { cn45-log -e "[LAYOUT] hyprctl tidak ditemukan"; return 1; }
    local out
    out="$(hyprctl eval "hl.config({ [\"general.layout\"] = \"$1\" })" 2>&1)" || {
        cn45-log -e "[LAYOUT] hyprland general.layout=$1 gagal: $out"
        return 1
    }
    return 0
}

_layout_apply() {
    case "$1" in
        umbriel)  _layout_apply_umbriel "$2" ;;
        hyprland) _layout_apply_hyprland "$2" ;;
        *) cn45-log -e "[LAYOUT] compositor tidak dikenal"; return 1 ;;
    esac
}

_layout_notify() {
    local name="${1:-}" label desc icon
    [[ -n "$name" ]] || return 0
    label="$(_layout_label "$name")"
    desc="$(_layout_desc "$name")"
    icon="$(_layout_icon "$name")"
    cn45-notify "Layout: $label" "$desc" 1800 "$icon" "low"
}

cn45_layout_main() {
    local action="${1:-status}" comp cur target
    comp="$(cn45_compositor)"

    case "$action" in
        status|current)
            cur="$(_layout_current "$comp")"
            printf '%s\n' "${cur:-unknown}"
            return 0
            ;;
        notify|--notify)
            target="${2:-}"
            if [[ -z "$target" ]]; then
                cn45-log -e "[LAYOUT] pakai: cn45 layout notify <layout>"
                return 1
            fi
            _layout_notify "$target"
            return 0
            ;;
        -h|--help|help)
            printf 'Usage: cn45 layout [status|cycle|<layout>]\n'
            printf 'Native layouts: %s\n' "$(_layout_order "$comp")"
            return 0
            ;;
    esac

    if [[ "$comp" != umbriel && "$comp" != hyprland ]]; then
        cn45-log -e "[LAYOUT] tidak ada sesi Hyprland/Umbriel yang terdeteksi"
        return 1
    fi

    cur="$(_layout_current "$comp")"
    case "$action" in
        cycle|next|toggle) target="$(_layout_next "$comp" "$cur")" ;;
        *)                 target="$action" ;;
    esac

    if ! _layout_valid "$comp" "$target"; then
        cn45-log -e "[LAYOUT] layout '$target' tidak didukung di $comp (native: $(_layout_order "$comp"))"
        return 1
    fi

    _layout_apply "$comp" "$target" || return 1

    # Umbriel mengganti layout per-workspace aktif; tampilkan hasil aktualnya.
    if [[ "$comp" == umbriel ]]; then
        local actual
        actual="$(_layout_current umbriel)"
        [[ -n "$actual" ]] && target="$actual"
    fi
    _layout_notify "$target"
    return 0
}
