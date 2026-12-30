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
    local ok=0 warn=0 fail=0 c json=0 arg
    local -a records=()
    while (( $# )); do
        arg="$1"; shift
        case "$arg" in
            --json) json=1 ;;
            -h|--help)
                printf 'Usage: cn45 doctor [--json]\n'
                return 0
                ;;
            *) printf '[cn45] doctor: unknown option: %s\n' "$arg" >&2; return 2 ;;
        esac
    done
    local G="\033[1;32m" Y="\033[1;33m" R="\033[1;31m" D="\033[2m" N="\033[0m"
    if [[ "$json" == 1 || ! -t 1 || -n "${NO_COLOR:-}" ]]; then G=""; Y=""; R=""; D=""; N=""; fi

    _d_record() { # <ok|warn|fail> <message> [detail]
        records+=("$1"$'\t'"$2"$'\t'"${3:-}")
    }
    _d_ok() {
        _d_record ok "$1" ""
        if [[ "$json" == 0 ]]; then printf "  ${G}✓${N} %s\n" "$1"; fi
        ok=$((ok + 1))
    }
    _d_warn() {
        _d_record warn "$1" "${2:-}"
        if [[ "$json" == 0 ]]; then printf "  ${Y}!${N} %s ${D}%s${N}\n" "$1" "${2:-}"; fi
        warn=$((warn + 1))
    }
    _d_fail() {
        _d_record fail "$1" "${2:-}"
        if [[ "$json" == 0 ]]; then printf "  ${R}✗${N} %s ${D}%s${N}\n" "$1" "${2:-}"; fi
        fail=$((fail + 1))
    }
    _d_head() {
        if [[ "$json" == 0 ]]; then printf "\n%s\n" "$1"; fi
    }

    _d_cmd() { # <required|optional> <command> <what it is for>
        if cn45-has "$2"; then _d_ok "$2"
        elif [[ "$1" == required ]]; then _d_fail "$2" "$3"
        else _d_warn "$2" "$3"
        fi
    }

    if [[ "$json" == 0 ]]; then printf "cn45 %s: doctor\n" "$CN45_VERSION"; fi

    _d_head "Core (required)"
    _d_cmd required jq                  "JSON parsing"
    _d_cmd required noctalia            "shell: bar, launcher, OSD, notifications"
    _d_cmd required app2unit            "launches apps as systemd units"
    _d_cmd required systemctl           "user services"
    _d_cmd required dbus-update-activation-environment "session environment"
    _d_cmd required gsettings           "GTK theme and dark mode"

    local comp; comp="$(cn45_compositor)"
    _d_head "Compositor (detected: $comp)"
    if [[ "$comp" == hyprland ]]; then
        _d_cmd required hyprctl         "Hyprland control"
        _d_cmd optional umbriel         "Umbriel control (optional)"
    elif [[ "$comp" == umbriel ]]; then
        _d_cmd required umbriel         "Umbriel control"
        _d_cmd optional hyprctl         "Hyprland control (optional)"
    else
        _d_cmd optional hyprctl         "Hyprland control"
        _d_cmd optional umbriel         "Umbriel control"
        _d_warn "no Hyprland/Umbriel session detected" "(set CN45_COMPOSITOR=hyprland|umbriel if needed)"
    fi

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
    for c in "$XDG_CONFIG_HOME/qt6ct/colors/noctalia.conf" "$XDG_CONFIG_HOME/qt5ct/colors/noctalia.conf" \
             "$XDG_CONFIG_HOME/Kvantum/Noctalia/Noctalia.kvconfig" "$CN45_DATA_DIR/kvantum/colors.ini"; do
        if [[ -f "$c" ]]; then _d_ok "${c#"$HOME"/}"
        else _d_warn "${c#"$HOME"/}" "not created yet: run noctalia msg templates-apply"; fi
    done

    local qtconf qtq qtlabel
    for qtlabel in qt6ct qt5ct; do
        qtconf="$XDG_CONFIG_HOME/$qtlabel/$qtlabel.conf"
        [[ -r "$qtconf" ]] || continue
        qtq="$(sed -n 's/^[[:space:]]*color_scheme_path[[:space:]]*=[[:space:]]*//p' "$qtconf" | head -n1)"
        case "$qtq" in
            \~/*) qtq="$HOME/${qtq#\~/}" ;;
        esac
        if [[ -n "$qtq" && -r "$qtq" ]]; then
            _d_ok "$qtlabel color scheme resolves"
        else
            _d_warn "$qtlabel color_scheme_path not found" "${qtq:-unset in ${qtconf#"$HOME"/}}"
        fi
    done

    _d_head "Apps (optional)"
    for c in "${CN45_TERM:-kitty}" "${CN45_BROWSER:-firefox}" "${CN45_EDITOR_GUI:-kate}" \
             "${CN45_FILEMAN:-luciole}" "${CN45_MAIL:-thunderbird}" "${APP_TERM:-alacritty}" micro; do
        _d_cmd optional "$c" "launcher target"
    done

    _d_head "Arch maintenance (optional)"
    _d_cmd optional checkupdates "update counter (pacman-contrib)"
    _d_cmd optional flock        "log locking"

    _d_head "Layout"
    local f
    for f in lib/cn45-core.sh lib/cn45-run.sh lib/cn45-ctrl.sh lib/cn45-look.sh \
             lib/cn45-layout.sh lib/cn45-sync.sh lib/cn45-theme.sh lib/cn45-doctor.sh \
             lib/cn45-kvantum.sh lib/cn45-shell.sh sync.manifest \
             hypr/land.lua hypr/loader.lua hypr/cn45.lua \
             umbriel/settings.toml umbriel/env.toml umbriel/style.toml \
             umbriel/winrules.toml umbriel/keybinds.toml; do
        if [[ -r "$CN45_DATA_DIR/$f" ]]; then _d_ok "$f"; else _d_fail "$f" "missing in $CN45_DATA_DIR"; fi
    done

    # True when [include.optional].files in a TOML file contains the given name.
    _d_optional_has() {
        awk -v needle="$2" '
            {
                line = $0
                sub(/#.*/, "", line)
                if (line ~ /^[[:space:]]*\[/) {
                    in_opt = (line ~ /^[[:space:]]*\[include\.optional\][[:space:]]*$/)
                }
                if (in_opt) text = text line "\n"
            }
            END {
                q = sprintf("%c", 39)
                if (index(text, "\"" needle "\"") || index(text, q needle q)) exit 0
                exit 1
            }
        ' "$1"
    }

    # Last path listed in [include.optional].files (one per line, quotes stripped).
    _d_optional_last() {
        awk '
            {
                line = $0
                sub(/#.*/, "", line)
                if (line ~ /^[[:space:]]*\[/) {
                    in_opt = (line ~ /^[[:space:]]*\[include\.optional\][[:space:]]*$/)
                    next
                }
                if (!in_opt) next
                if (!collecting && line ~ /^[[:space:]]*files[[:space:]]*=/) collecting = 1
                if (collecting) {
                    buf = buf line "\n"
                    if (line ~ /\]/) collecting = 0
                }
            }
            END {
                last = ""
                s = buf
                while (match(s, /"[^"]*"/)) {
                    last = substr(s, RSTART + 1, RLENGTH - 2)
                    s = substr(s, RSTART + RLENGTH)
                }
                if (last != "") print last
            }
        ' "$1"
    }

    # Returns 0 if settings.toml sets [theme.templates].builtin_ids with umbriel,
    # 1 if it overrides builtin_ids without umbriel, 2 when there is no override.
    _d_settings_override_ids() {
        local file="$XDG_STATE_HOME/noctalia/settings.toml" line
        [[ -r "$file" ]] || return 2
        line="$(awk '
            {
                raw = $0
                sub(/#.*/, "", raw)
                if (raw ~ /^[[:space:]]*\[theme\.templates\][[:space:]]*$/) { in_tt = 1; next }
                if (raw ~ /^[[:space:]]*\[/) in_tt = 0
                if (in_tt && raw ~ /^[[:space:]]*builtin_ids[[:space:]]*=/) collecting = 1
                if (collecting) {
                    buf = buf raw "\n"
                    if (raw ~ /\]/) { printf "%s", buf; exit }
                }
            }' "$file")"
        [[ -n "$line" ]] || return 2
        [[ "$line" == *'"umbriel"'* || "$line" == *"'umbriel'"* ]]
    }

    local ub_cfg="$XDG_CONFIG_HOME/umbriel/config.toml"
    local ub_theme="$XDG_CONFIG_HOME/umbriel/noctalia.toml"
    local nc_theme="$XDG_CONFIG_HOME/noctalia/theme.toml"
    if [[ -r "$ub_cfg" ]]; then
        _d_ok ".config/umbriel/config.toml"
        if ! _d_optional_has "$ub_cfg" "noctalia.toml"; then
            _d_fail "Umbriel config does not include noctalia.toml" "add it last in [include.optional].files"
        else
            local ub_last=""
            ub_last="$(_d_optional_last "$ub_cfg")"
            if [[ "$ub_last" == "noctalia.toml" || "$ub_last" == */noctalia.toml ]]; then
                _d_ok "Umbriel config includes noctalia.toml last"
            else
                _d_fail "Umbriel noctalia.toml is not the last include" "move it to the end of [include.optional].files (last: ${ub_last:-?})"
            fi
        fi
    else
        _d_warn ".config/umbriel/config.toml missing" "Umbriel session needs it"
    fi

    local user_umbriel="" user_umbriel_rel=""
    user_umbriel="$(grep -lE '^[[:space:]]*\[theme\.templates\.user\.umbriel\][[:space:]]*$' \
        "$XDG_CONFIG_HOME/noctalia"/*.toml "$XDG_STATE_HOME/noctalia/settings.toml" 2>/dev/null | head -n1 || true)"
    if [[ -n "$user_umbriel" ]]; then
        user_umbriel_rel="${user_umbriel#"$HOME"/}"
        _d_fail "user umbriel template overrides built-in" "$user_umbriel_rel (remove it)"
    fi

    local eff_ids=""
    if cn45-has "$NOCTALIA_BIN" && pgrep -x noctalia >/dev/null 2>&1; then
        eff_ids="$("$NOCTALIA_BIN" msg config-get theme.templates.builtin_ids 2>/dev/null || true)"
    fi
    if [[ -n "$eff_ids" ]]; then
        if [[ "$eff_ids" == *umbriel* ]]; then
            _d_ok "Noctalia Umbriel template enabled (effective)"
        else
            _d_fail "Noctalia Umbriel template disabled by override" "remove builtin_ids from settings.toml"
        fi
    else
        local override_rc=0
        _d_settings_override_ids || override_rc=$?
        if (( override_rc == 0 )); then
            _d_ok "Noctalia Umbriel template enabled"
        elif (( override_rc == 1 )); then
            _d_fail "Noctalia Umbriel template disabled by settings.toml" "remove builtin_ids override or add \"umbriel\""
        elif [[ -r "$nc_theme" ]] && grep -Eq 'builtin_ids[^#]*"umbriel"' "$nc_theme"; then
            _d_ok "Noctalia Umbriel template enabled"
        elif [[ -r "$nc_theme" ]]; then
            _d_warn "Noctalia Umbriel template not in builtin_ids" "add \"umbriel\" to theme.toml"
        fi
    fi

    if [[ -r "$XDG_STATE_HOME/noctalia/settings.toml" ]]; then
        awk '
            {
                raw = $0
                sub(/#.*/, "", raw)
                if (raw ~ /^[[:space:]]*\[theme\]/ || raw ~ /^[[:space:]]*\[theme\.templates\]/) found = 1
            }
            END { exit !found }
        ' "$XDG_STATE_HOME/noctalia/settings.toml" \
            && _d_warn "settings.toml overrides [theme]" "keep theme.toml authoritative: remove [theme] sections from ~/.local/state/noctalia/settings.toml"
    fi

    if [[ -s "$ub_theme" ]] && grep -q '^\[colors\]' "$ub_theme"; then
        if grep -q '{{' "$ub_theme"; then
            _d_fail ".config/umbriel/noctalia.toml has unrendered placeholders" "run: noctalia msg templates-apply"
        else
            _d_ok ".config/umbriel/noctalia.toml"
        fi
    elif [[ -e "$ub_theme" ]]; then
        _d_warn ".config/umbriel/noctalia.toml looks empty/invalid" "run: noctalia msg templates-apply"
    else
        _d_warn ".config/umbriel/noctalia.toml missing" "enable umbriel template + run: noctalia msg templates-apply"
    fi
    case ":$PATH:" in
        *":$HOME/.local/bin:"*) _d_ok "~/.local/bin is in PATH" ;;
        *) _d_fail "~/.local/bin is not in PATH" "Hyprland/Umbriel keybinds call cn45 from there" ;;
    esac
    if [[ -w "$CN45_STATE_DIR" ]]; then _d_ok "state dir writable ($CN45_STATE_DIR)"; else _d_fail "state dir not writable" "$CN45_STATE_DIR"; fi
    if [[ -d "$WALL_DIR" ]]; then _d_ok "wallpapers: $WALL_DIR"; else _d_warn "wallpaper dir missing" "$WALL_DIR"; fi

    _d_head "Version"
    local lua_ver
    lua_ver="$(sed -n 's/^M\.version[[:space:]]*=[[:space:]]*"\([^"]*\)".*/\1/p' \
        "$CN45_DATA_DIR/hypr/cn45.lua" 2>/dev/null | head -n1)"
    if [[ "$lua_ver" == "$CN45_VERSION" ]]; then
        _d_ok "VERSION matches M.version ($CN45_VERSION)"
    else
        _d_fail "VERSION/M.version mismatch" "VERSION=$CN45_VERSION cn45.lua=${lua_ver:-?}"
    fi
    local repo_ver=""
    if declare -F cn45_repo_root >/dev/null 2>&1 && repo_ver="$(cn45_repo_root "" 1 2>/dev/null)"; then
        local ver_re="${CN45_VERSION//./\\.}" repo_version
        repo_version="$(tr -d '[:space:]' < "$repo_ver/dotfiles/.local/share/cn45/VERSION" 2>/dev/null || true)"
        if [[ "$repo_version" == "$CN45_VERSION" ]]; then
            _d_ok "repo VERSION matches live ($repo_version)"
        else
            _d_warn "repo VERSION differs from live" "repo=${repo_version:-?} live=$CN45_VERSION"
        fi
        if [[ -r "$repo_ver/README.md" ]] && grep -Eq "What's new in ${ver_re}|cn45 ${ver_re}|Version[[:space:]]+${ver_re}" "$repo_ver/README.md"; then
            _d_ok "README references version $CN45_VERSION"
        else
            _d_warn "README version mention not found" "expected What's new in $CN45_VERSION"
        fi
        if [[ -r "$repo_ver/dotfiles/.local/share/cn45/sync.manifest" ]]; then
            _d_ok "sync manifest present"
        else
            _d_fail "sync manifest missing" "$repo_ver/dotfiles/.local/share/cn45/sync.manifest"
        fi
    else
        _d_warn "dotfiles repo not found" "use --repo/CN45_REPO or run from the repo for sync/theme checks"
    fi

    _d_head "Runtime"
    if cn45-has "$NOCTALIA_BIN"; then
        local nc_out
        if nc_out="$("$NOCTALIA_BIN" config validate 2>&1)"; then
            _d_ok "Noctalia config valid"
        else
            _d_fail "Noctalia config invalid" ""
            if [[ "$json" == 0 ]]; then printf '%s\n' "$nc_out" | sed 's/^/      /'; fi
        fi
    fi
    if cn45-has umbriel && [[ -f "$XDG_CONFIG_HOME/umbriel/config.toml" ]]; then
        local ub_out
        if ub_out="$(umbriel config validate -c "$XDG_CONFIG_HOME/umbriel/config.toml" 2>&1)"; then
            _d_ok "Umbriel config valid"
        else
            _d_fail "Umbriel config invalid" ""
            if [[ "$json" == 0 ]]; then printf '%s\n' "$ub_out" | sed 's/^/      /'; fi
        fi
    fi
    if [[ "$comp" == umbriel ]]; then
        if cn45-has umbriel && umbriel outputs --json >/dev/null 2>&1; then
            _d_ok "Umbriel running ($(umbriel --version 2>/dev/null | head -n1))"
        else
            _d_warn "Umbriel is not running" "(skipping live checks)"
        fi
    elif cn45-has hyprctl && hyprctl version >/dev/null 2>&1; then
        _d_ok "Hyprland running ($(hyprctl version -j 2>/dev/null | jq -r '.tag // .version // "?"' 2>/dev/null))"
        local errs
        errs="$(hyprctl configerrors 2>/dev/null || true)"
        if [[ -z "${errs//[[:space:]]/}" ]]; then _d_ok "no config errors"; else _d_fail "Hyprland reports config errors" ""; if [[ "$json" == 0 ]]; then printf '%s\n' "$errs" | sed 's/^/      /'; fi; fi
    else
        _d_warn "Hyprland is not running" "(skipping live checks)"
    fi
    if pgrep -x noctalia >/dev/null 2>&1; then _d_ok "noctalia running"; else _d_warn "noctalia not running" "run: cn45 ctrl --refresh"; fi
    if [[ -f "$CN45_STATE_DIR/gamemode.state" ]]; then _d_warn "gamemode is ON" "(cn45 ctrl --gamemode off)"; fi

    if [[ "$json" == 1 ]]; then
        if cn45-has jq; then
            printf '%s\n' "${records[@]}" | jq -R -s \
                --argjson ok "$ok" --argjson warnings "$warn" --argjson failed "$fail" '
                split("\n")
                | map(select(length > 0) | split("\t")
                    | {status: .[0], message: .[1], detail: (.[2] // "")})
                | {ok: $ok, warnings: $warnings, failed: $failed, checks: .}'
        else
            printf '{"ok":%s,"warnings":%s,"failed":%s,"checks":[]}\n' "$ok" "$warn" "$fail"
        fi
    else
        printf "\n%s ok, %s warnings, %s failed\n" "$ok" "$warn" "$fail"
    fi
    (( fail == 0 ))
}
