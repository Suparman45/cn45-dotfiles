#!/usr/bin/env bash
# =============================================================================
# CN45 Run: session bootstrap, environment handlers and app launcher
# https://github.com/Suparman45
# =============================================================================

if [[ -n "${_CN45_RUN_LOADED:-}" ]]; then
    return 0
fi
_CN45_RUN_LOADED=1

# Launch through app2unit (systemd unit / scope per app).
_cn45_launch() {
    if ! cn45-has app2unit; then
        cn45-log -e "[RUN] app2unit not found in PATH"
        return 127
    fi
    app2unit "$@"
}

# Start a long-lived helper if it is installed:  _cn45_svc <slice> <cmd> [args...]
_cn45_svc() {
    local slice="$1"
    shift
    if ! cn45-has "$1"; then
        cn45-log -w "[RUN] skipped (not installed): $1"
        return 0
    fi
    _cn45_launch -t service -s "$slice" "$@"
}

# Launch a user-facing app, tell the user when it is missing.
_cn45_app() {
    if ! cn45-has "$1"; then
        cn45-log -e "[RUN] not installed: $1"
        cn45-notify "Not installed" "$1" 3000
        return 127
    fi
    _cn45_launch -s a "$@"
}

_cn45_ini_get() { # <file> <key>
    [[ -f "$1" ]] || return 0
    sed -n "s/^$2=//p" "$1" | head -n1 | tr -d '"'
}

# -----------------------------------------------------------------------------
# Environment handlers
# -----------------------------------------------------------------------------
cn45-env() {
    case "${1:-}" in
        --import)
            cn45-log -s "🌐 Importing environment..."
            local -a names=() n
            for n in WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP XDG_SESSION_TYPE \
                     DISPLAY HYPRLAND_INSTANCE_SIGNATURE UMBRIEL_SOCKET XCURSOR_THEME XCURSOR_SIZE; do
                [[ -n "${!n:-}" ]] && names+=("$n")
            done
            if (( ${#names[@]} )); then
                dbus-update-activation-environment --systemd "${names[@]}" >/dev/null 2>&1 || true
            fi
            ;;

        --update)
            cn45-log -s "🔄 Updating XDG portals..."
            local -a names=() n
            for n in WAYLAND_DISPLAY XDG_CURRENT_DESKTOP XDG_SESSION_DESKTOP XDG_SESSION_TYPE \
                     DISPLAY HYPRLAND_INSTANCE_SIGNATURE UMBRIEL_SOCKET XCURSOR_THEME XCURSOR_SIZE; do
                [[ -n "${!n:-}" ]] && names+=("$n")
            done
            if (( ${#names[@]} )) && cn45-has systemctl; then
                systemctl --user import-environment "${names[@]}" >/dev/null 2>&1 || true
            fi
            ;;

        --export)
            if cn45-has uwsm; then
                cn45-log -s "📤 Exporting environment..."
                uwsm finalize >/dev/null 2>&1 || true
            else
                cn45-log -d "uwsm not installed, skipping finalize"
            fi
            ;;

        --polkit)
            local -a agents=(
                /usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1
                /usr/libexec/hyprpolkitagent
                /usr/lib/hyprpolkitagent
                /usr/lib/hyprpolkitagent/hyprpolkitagent
                /usr/lib/polkit-kde-authentication-agent-1
                /usr/libexec/polkit-gnome-authentication-agent-1
                /usr/libexec/polkit-mate-authentication-agent-1
                /usr/lib/x86_64-linux-gnu/libexec/polkit-kde-authentication-agent-1
                /usr/lib/policykit-1-gnome/polkit-gnome-authentication-agent-1
            )
            local agent="" f
            for f in "${agents[@]}"; do
                # -f too: -x alone is true for directories (e.g. /usr/lib/hyprpolkitagent)
                if [[ -f "$f" && -x "$f" ]]; then agent="$f"; break; fi
            done
            if [[ -z "$agent" ]]; then
                cn45-log -e "⚠️  No valid Polkit agent found. Please install one."
            else
                cn45-log -s "✅ Polkit agent found: $agent"
                _cn45_launch -t service "$agent"
            fi
            ;;

        *) cn45-log -e "❌ Unknown environment flag: '${1:-}'" ;;
    esac
}

# -----------------------------------------------------------------------------
# Extended loaders (GTK, cursor, clipboard, input method, tray)
# -----------------------------------------------------------------------------
cn45-extend() {
    local gtk3_conf="$HOME/.config/gtk-3.0/settings.ini"
    local gtk4_conf="$HOME/.config/gtk-4.0/settings.ini"
    local cursor_conf="$HOME/.icons/default/index.theme"

    case "${1:-}" in
        --gtk)
            local conf=""
            if   [[ -f "$gtk3_conf" ]]; then conf="$gtk3_conf"; cn45-log -w "🎨 Loading GTK3 configuration..."
            elif [[ -f "$gtk4_conf" ]]; then conf="$gtk4_conf"; cn45-log -w "🎨 Loading GTK4 configuration..."
            else cn45-log -e "⚠️  No GTK config found, skipping..."; return 0
            fi
            if ! cn45-has gsettings; then
                cn45-log -e "❌ gsettings not found, skipping GTK apply"
                return 1
            fi

            local gtk_theme icon_theme cursor_theme
            gtk_theme="$(_cn45_ini_get "$conf" gtk-theme-name)"
            icon_theme="$(_cn45_ini_get "$conf" gtk-icon-theme-name)"
            cursor_theme="$(_cn45_ini_get "$conf" gtk-cursor-theme-name)"

            {
                # source of truth: the settings.ini written by nwg-look
                local font_name; font_name="$(_cn45_ini_get "$conf" gtk-font-name)"
                [[ -z "$gtk_theme" ]] || _cn45_launch -t service -s s gsettings set org.gnome.desktop.interface gtk-theme "$gtk_theme"
                [[ -z "$font_name" ]] || _cn45_launch -t service -s s gsettings set org.gnome.desktop.interface font-name "$font_name"
                # empty values are skipped so gsettings is never set to ""
                [[ -z "$icon_theme"   ]] || _cn45_launch -t service -s s gsettings set org.gnome.desktop.interface icon-theme "$icon_theme"
                [[ -z "$cursor_theme" ]] || _cn45_launch -t service -s s gsettings set org.gnome.desktop.interface cursor-theme "$cursor_theme"
                _cn45_launch -t service -s s gsettings set org.gnome.desktop.interface cursor-size "${CURSOR_SIZE:-24}"
            } >/dev/null 2>&1 &

            cn45-log -s "✅ GTK applied → Icon: $icon_theme | Cursor: $cursor_theme (GTK: $gtk_theme)"
            ;;

        --cursor)
            local theme="" size=""
            if [[ -f "$cursor_conf" ]]; then
                theme="$(_cn45_ini_get "$cursor_conf" Inherits)"
                size="${CURSOR_SIZE:-24}"
            elif [[ -f "$gtk3_conf" ]]; then
                theme="$(_cn45_ini_get "$gtk3_conf" gtk-cursor-theme-name)"
                size="$(_cn45_ini_get "$gtk3_conf" gtk-cursor-theme-size)"
            else
                cn45-log -e "⚠️  No cursor config found, skipping..."
                return 0
            fi
            if [[ -z "$theme" ]]; then
                cn45-log -e "⚠️  Cursor theme name is empty, skipping..."
                return 0
            fi
            if cn45_compositor_apply_cursor "$theme" "${size:-24}"; then
                cn45-log -s "✅ Cursor applied → Theme: $theme (${size:-24})"
            else
                cn45-log -e "⚠️  Could not apply cursor via running compositor, skipping"
            fi
            ;;

        --cliphist)
            if cn45-has cliphist && cn45-has wl-paste; then
                _cn45_launch -t service -s b wl-paste --type text  --watch cliphist store &
                _cn45_launch -t service -s b wl-paste --type image --watch cliphist store &
            else
                cn45-log -w "[RUN] clipboard history needs cliphist + wl-clipboard"
            fi
            ;;

        --fcitx)
            # only start it when nothing else (autostart entry, uwsm) already did
            if pgrep -x fcitx5 >/dev/null 2>&1; then
                cn45-log -d "fcitx5 already running"
            else
                _cn45_svc b fcitx5 -d &
            fi
            ;;

        --tray) _cn45_svc b nm-applet --indicator & ;;

        *) cn45-log -e "❌ Unknown extend flag: '${1:-}'" ;;
    esac
}

# -----------------------------------------------------------------------------
# start <module>
# -----------------------------------------------------------------------------
cn45_run_start() {
    local target="${1:-}"
    case "$target" in
        autorun)
            cn45-env --import
            cn45-env --update
            cn45-env --export
            # polkit, clipboard, idle, night light & tray are already handled by Noctalia
            cn45-extend --gtk
            cn45-extend --cursor
            cn45-extend --fcitx
            _cn45_svc a noctalia
            wait || true
            ;;

        ctrl-need-start)
            cn45-extend --cursor
            _cn45_svc a noctalia
            ;;

        # Apps (override with CN45_TERM / CN45_BROWSER / ...)
        term)     _cn45_app "${CN45_TERM:-kitty}" ;;
        browser)  _cn45_app "${CN45_BROWSER:-firefox}" ;;
        editor)   _cn45_app "${CN45_EDITOR_GUI:-kate}" ;;
        fileman)
            local fm="${CN45_FILEMAN:-}" f
            if [[ -z "$fm" ]]; then
                for f in luciole thunar nautilus dolphin; do cn45-has "$f" && { fm="$f"; break; }; done
            fi
            _cn45_app "${fm:-thunar}" ;;
        mail)     _cn45_app "${CN45_MAIL:-thunderbird}" ;;

        # Noctalia panels
        launcher) noct -m panel-toggle launcher ;;
        secure)   noct -m panel-toggle suparman45/cn45-security:panel ;;

        *)
            cn45-log -e "Unknown module: '$target' 🗿"
            return 1
            ;;
    esac
}

# -----------------------------------------------------------------------------
# Entry point called by bin/cn45 run
#   cn45 run start <module>   |   cn45 run -e <file>   |   cn45 run <app2unit args...>
# -----------------------------------------------------------------------------
cn45_run_main() {
    case "${1:-}" in
        start)     shift; cn45_run_start "${1:-}" ;;
        -e|--edit) shift; _cn45_launch -T "${CN45_EDITOR_TUI:-micro}" "${1:-}" ;;
        *)         _cn45_launch "$@" ;;
    esac
}
