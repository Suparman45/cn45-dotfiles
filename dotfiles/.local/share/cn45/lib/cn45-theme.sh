#!/usr/bin/env bash
# =============================================================================
# CN45 Theme: inspect, export and repair Noctalia theme state
# https://github.com/Suparman45
# =============================================================================

if [[ -n "${_CN45_THEME_LOADED:-}" ]]; then return 0; fi
_CN45_THEME_LOADED=1

_theme_unquote() {
    local v="${1:-}"
    v="${v#\'}"; v="${v%\'}"
    v="${v#\"}"; v="${v%\"}"
    printf '%s\n' "$v"
}

# _theme_toml_get <file> <section> <key>
_theme_toml_get() {
    local file="$1" section="$2" key="$3"
    [[ -r "$file" ]] || return 0
    awk -v section="$section" -v key="$key" '
        {
            line = $0
            sub(/#.*/, "", line)
            if (line ~ /^[[:space:]]*\[/) {
                trimmed = line
                gsub(/^[[:space:]]+|[[:space:]]+$/, "", trimmed)
                in_sec = (trimmed == "[" section "]")
                next
            }
            if (!in_sec) next
            if (line ~ "^[[:space:]]*" key "[[:space:]]*=") {
                sub("^[[:space:]]*" key "[[:space:]]*=[[:space:]]*", "", line)
                sub(/[[:space:]]+$/, "", line)
                q = sprintf("%c", 39)
                if (substr(line, 1, 1) == q && substr(line, length(line), 1) == q && length(line) >= 2)
                    line = substr(line, 2, length(line) - 2)
                else if (substr(line, 1, 1) == "\"" && substr(line, length(line), 1) == "\"" && length(line) >= 2)
                    line = substr(line, 2, length(line) - 2)
                print line
                exit
            }
        }
    ' "$file"
}

_theme_msg() {
    cn45-has "$NOCTALIA_BIN" || return 127
    local -a cmd=("$NOCTALIA_BIN" msg "$@")
    if cn45-has timeout; then
        timeout 3 "${cmd[@]}" 2>/dev/null
    else
        "${cmd[@]}" 2>/dev/null
    fi
}

# Print key/value lines from every [theme*] section in settings.toml.
# Returns 0 when at least one such section exists, 1 otherwise.
_theme_settings_override() {
    local file="$1"
    [[ -r "$file" ]] || return 1
    awk '
        {
            raw = $0
            sub(/#.*/, "", raw)
            if (raw ~ /^[[:space:]]*\[/) {
                trimmed = raw
                gsub(/^[[:space:]]+|[[:space:]]+$/, "", trimmed)
                in_theme = (trimmed ~ /^\[theme(\]|\.)/)
                if (in_theme) found = 1
                next
            }
            if (!in_theme) next
            trimmed = raw
            gsub(/^[[:space:]]+|[[:space:]]+$/, "", trimmed)
            if (trimmed != "") print trimmed
        }
        END { exit (found ? 0 : 1) }
    ' "$file"
}

_theme_generated_list() {
    local repo="$1" manifest
    manifest="$(_sync_manifest_path "$repo")"
    [[ -r "$manifest" ]] || return 1
    awk '$1 == "generated" { print $2 }' "$manifest"
}

_theme_status() {
    local theme_file="$XDG_CONFIG_HOME/noctalia/theme.toml"
    local settings_file="$XDG_STATE_HOME/noctalia/settings.toml"
    local overrides="" line key val

    printf 'cn45 %s: theme\n\n' "$CN45_VERSION"
    printf 'Declarative theme: %s\n' "$theme_file"
    if [[ -r "$theme_file" ]]; then
        for key in mode shell_mode source wallpaper_scheme custom_palette builtin community_palette pure_black_dark; do
            val="$(_theme_toml_get "$theme_file" theme "$key")"
            printf '  %-18s %s\n' "$key:" "${val:-unset}"
        done
    else
        printf '  (missing)\n'
    fi

    printf '\nSettings override: %s\n' "$settings_file"
    if overrides="$(_theme_settings_override "$settings_file")"; then
        printf '  [theme] override present:\n'
        printf '%s\n' "$overrides" | sed 's/^/    /'
    else
        printf '  none (theme.toml is authoritative)\n'
    fi

    printf '\nLive effective (Noctalia):\n'
    if cn45-has "$NOCTALIA_BIN"; then
        line="$(_theme_msg color-scheme-get | head -n1 || true)"
        printf '  %-18s %s\n' "color-scheme:" "${line:-unavailable}"
        for key in mode shell_mode source builtin wallpaper_scheme custom_palette; do
            val="$(_theme_msg config-get "theme.$key" | head -n1 || true)"
            val="$(_theme_unquote "$val")"
            printf '  %-18s %s\n' "$key:" "${val:-unavailable}"
        done
    else
        printf '  (noctalia not found in PATH)\n'
    fi

    printf '\nGenerated snapshot:\n'
    local repo
    if repo="$(cn45_repo_root "" 1)"; then
        local rel st diff_n=0 miss_n=0 total=0
        printf '  repo: %s\n' "$repo"
        while IFS= read -r rel; do
            [[ -n "$rel" ]] || continue
            total=$((total + 1))
            if [[ ! -e "$HOME/$rel" && ! -L "$HOME/$rel" ]]; then
                st=missing; miss_n=$((miss_n + 1))
            elif ! cmp -s -- "$repo/dotfiles/$rel" "$HOME/$rel"; then
                st=diff; diff_n=$((diff_n + 1))
            else
                st=same
            fi
            case "$st" in
                diff)    printf '  DIFF  %s\n' "$rel" ;;
                missing) printf '  MISS  %s\n' "$rel" ;;
            esac
        done < <(_theme_generated_list "$repo")
        printf '  %s differ, %s missing of %s generated file(s)\n' "$diff_n" "$miss_n" "$total"
        printf '  Snapshot: cn45 theme export   Sync: cn45 sync --from-live --include-generated\n'
    else
        printf '  (dotfiles repo not found; use --repo DIR or set CN45_REPO)\n'
    fi
    return 0
}

_theme_export() {
    local dry="$1" yes="$2" repo_arg="$3" repo=""
    repo="$(cn45_repo_root "$repo_arg")" || return 1

    local -a rels=() plan=()
    mapfile -t rels < <({ printf '%s\n' ".config/noctalia/theme.toml"; _theme_generated_list "$repo"; })

    local rel st missing_total=0
    for rel in "${rels[@]}"; do
        [[ -n "$rel" ]] || continue
        if [[ ! -e "$HOME/$rel" && ! -L "$HOME/$rel" ]]; then
            missing_total=$((missing_total + 1))
            continue
        fi
        if [[ ! -e "$repo/dotfiles/$rel" ]]; then
            st=missing
        elif ! cmp -s -- "$repo/dotfiles/$rel" "$HOME/$rel"; then
            st=diff
        else
            continue
        fi
        plan+=("$st:$rel")
    done

    if (( missing_total > 0 )); then
        printf '  skipped %s file(s) missing in live\n' "$missing_total"
    fi
    if (( ${#plan[@]} == 0 )); then
        printf 'Nothing to export (theme snapshot is up to date)\n'
        return 0
    fi
    printf '%s theme snapshot live -> repo (%s file(s), repo %s):\n' \
        "$([[ "$dry" == 1 ]] && printf '[dry-run] would copy' || printf 'Export')" \
        "${#plan[@]}" "$repo"
    local item
    for item in "${plan[@]}"; do
        st="${item%%:*}"
        rel="${item#*:}"
        printf '  %-6s %s\n' "$([[ "$st" == missing ]] && printf 'CREATE' || printf 'UPDATE')" "$rel"
    done
    if _theme_settings_override "$XDG_STATE_HOME/noctalia/settings.toml" >/dev/null 2>&1; then
        printf 'Note: live settings.toml has a [theme] override; theme.toml is exported as-is.\n'
    fi
    printf '\n'
    _sync_confirm "Export ${#plan[@]} file(s) to the repo?" "$yes" "$dry" || return 0
    if (( dry )); then
        printf '[dry-run] no files changed\n'
        return 0
    fi
    for item in "${plan[@]}"; do
        rel="${item#*:}"
        mkdir -p -- "$(dirname -- "$repo/dotfiles/$rel")"
        cp --remove-destination --preserve=mode -- "$HOME/$rel" "$repo/dotfiles/$rel" || return 1
    done
    printf 'Exported %s file(s) to %s/dotfiles.\n' "${#plan[@]}" "$repo"
    return 0
}

_theme_reset() {
    local dry="$1" yes="$2" apply="$3"
    local settings_file="$XDG_STATE_HOME/noctalia/settings.toml"
    local backup_root="$XDG_STATE_HOME/cn45/backups"
    local backup tmp stamp

    if [[ ! -r "$settings_file" ]]; then
        printf 'No live Noctalia settings file: %s\n' "$settings_file"
        return 0
    fi
    if ! _theme_settings_override "$settings_file" >/dev/null 2>&1; then
        printf 'No [theme] override in %s; declarative theme.toml is already authoritative.\n' "$settings_file"
        return 0
    fi

    printf 'Remove [theme] override from %s:\n' "$settings_file"
    _theme_settings_override "$settings_file" | sed 's/^/  /'
    printf '\n'
    if (( dry )); then
        printf '[dry-run] no files changed\n'
        return 0
    fi
    _sync_confirm "Remove [theme] sections from settings.toml (backup first)?" "$yes" 0 || return 0

    mkdir -p -m 700 -- "$backup_root"
    stamp="$(date +%Y%m%d_%H%M%S)_$$"
    backup="$backup_root/theme-reset_$stamp.toml"
    cp -a -- "$settings_file" "$backup"

    tmp="$(mktemp "${settings_file}.XXXXXX")"
    awk '
        /^[[:space:]]*\[/ {
            raw = $0
            sub(/#.*/, "", raw)
            skip = (raw ~ /^[[:space:]]*\[theme(\]|\.)/)
        }
        !skip { print }
    ' "$settings_file" > "$tmp" || { rm -f -- "$tmp"; return 1; }
    chmod --reference="$settings_file" "$tmp" 2>/dev/null || true
    mv -- "$tmp" "$settings_file"
    printf 'Removed [theme] override (backup: %s).\n' "$backup"

    if (( apply )); then
        if cn45-has "$NOCTALIA_BIN"; then
            "$NOCTALIA_BIN" msg templates-apply
            printf 'Applied declarative theme with noctalia msg templates-apply.\n'
        else
            cn45-log -w "[THEME] noctalia not found; run 'noctalia msg templates-apply' later"
        fi
    else
        printf 'Run "noctalia msg templates-apply" (or cn45 theme apply) to regenerate files.\n'
    fi
    return 0
}

_theme_set() {
    local key="$1" value="$2" dry="$3" live="$4" repo_arg="$5"
    local target palette_dir
    if (( live )); then
        target="$XDG_CONFIG_HOME/noctalia/theme.toml"
    else
        local repo
        if repo="$(cn45_repo_root "$repo_arg" 1)"; then
            target="$repo/dotfiles/.config/noctalia/theme.toml"
        else
            target="$XDG_CONFIG_HOME/noctalia/theme.toml"
        fi
    fi

    case "$key" in
        mode|shell_mode)
            [[ "$value" =~ ^(dark|light|auto)$ ]] || { cn45-log -e "[THEME] $key must be dark, light or auto"; return 2; } ;;
        source)
            [[ "$value" =~ ^(builtin|wallpaper|community|custom)$ ]] || { cn45-log -e "[THEME] source must be builtin, wallpaper, community or custom"; return 2; } ;;
        pure_black_dark)
            [[ "$value" =~ ^(true|false)$ ]] || { cn45-log -e "[THEME] pure_black_dark must be true or false"; return 2; } ;;
        wallpaper_scheme)
            [[ "$value" =~ ^[a-z0-9_-]+$ ]] || { cn45-log -e "[THEME] wallpaper_scheme must match [a-z0-9_-]+"; return 2; } ;;
        builtin|community_palette|custom_palette)
            [[ -n "$value" && ! "$value" =~ [[:space:]\"] ]] || { cn45-log -e "[THEME] invalid value for $key"; return 2; } ;;
        *)
            cn45-log -e "[THEME] unknown key: $key (allowed: mode shell_mode source wallpaper_scheme custom_palette builtin community_palette pure_black_dark)"
            return 2
            ;;
    esac

    [[ -r "$target" ]] || { cn45-log -e "[THEME] theme file not found: $target"; return 1; }
    if [[ "$key" == custom_palette ]]; then
        palette_dir="${target%/*}/palettes"
        if [[ ! -r "$palette_dir/$value.json" && ! -r "$XDG_CONFIG_HOME/noctalia/palettes/$value.json" ]]; then
            cn45-log -w "[THEME] palette file not found for '$value' (expected palettes/$value.json)"
        fi
    fi

    local current tmp
    current="$(_theme_toml_get "$target" theme "$key")"
    printf 'Target: %s\n' "$target"
    if (( dry )); then
        printf '[dry-run] %s: %s -> %s\n' "$key" "${current:-unset}" "$value"
        return 0
    fi

    local unquoted=0
    [[ "$key" == pure_black_dark ]] && unquoted=1
    tmp="$(mktemp "${target}.XXXXXX")"
    awk -v key="$key" -v val="$value" -v unquoted="$unquoted" '
        BEGIN { in_theme = 0; done = 0 }
        {
            raw = $0
            stripped = raw
            sub(/#.*/, "", stripped)
            if (stripped ~ /^[[:space:]]*\[/) {
                trimmed = stripped
                gsub(/^[[:space:]]+|[[:space:]]+$/, "", trimmed)
                if (in_theme && !done) {
                    print (unquoted ? (key " = " val) : (key " = \"" val "\""))
                    done = 1
                }
                in_theme = (trimmed == "[theme]")
                print
                next
            }
            if (in_theme && !done && stripped ~ "^[[:space:]]*" key "[[:space:]]*=") {
                print (unquoted ? (key " = " val) : (key " = \"" val "\""))
                done = 1
                next
            }
            print
        }
        END {
            if (in_theme && !done) {
                print (unquoted ? (key " = " val) : (key " = \"" val "\""))
                done = 1
            }
            if (in_theme) done = 1
            if (!done) exit 3
            exit 0
        }
    ' "$target" > "$tmp" || {
        rm -f -- "$tmp"
        cn45-log -e "[THEME] no [theme] section in $target"
        return 1
    }
    chmod --reference="$target" "$tmp" 2>/dev/null || true
    mv -- "$tmp" "$target"
    printf 'Updated %s: %s = "%s"\n' "$target" "$key" "$value"
    if (( live )); then
        printf 'Run "cn45 theme apply" (or noctalia msg templates-apply) to regenerate files.\n'
    else
        printf 'Sync to live with "cn45 sync --to-live" and apply with "noctalia msg templates-apply".\n'
    fi
    return 0
}

_theme_apply() {
    local dry="$1"
    if (( dry )); then
        printf '[dry-run] would run: %s msg templates-apply\n' "$NOCTALIA_BIN"
        return 0
    fi
    cn45-has "$NOCTALIA_BIN" || { cn45-log -e "[THEME] '$NOCTALIA_BIN' not found in PATH"; return 127; }
    "$NOCTALIA_BIN" msg templates-apply
    printf 'Theme templates applied.\n'
}

_theme_usage() {
    cat <<'USAGE'
Usage: cn45 theme [status|export|reset|apply|set] [options]

  status                      show declarative theme, live override and snapshot drift
  export [--dry-run]          copy live theme.toml + generated files -> repo
  reset [--dry-run] [--apply] remove [theme] override from live settings.toml
  apply                       run: noctalia msg templates-apply
  set <key> <value>           update a [theme] key (repo theme.toml if found)

Options:
  --repo DIR      dotfiles repo root (default: CN45_REPO, state file, $PWD)
  --live          with `set`: edit live ~/.config/noctalia/theme.toml instead
  --dry-run, -n   show the plan without changing anything
  --yes, -y       skip the confirmation prompt
  --apply         with `reset`: run templates-apply after removing the override

Keys for `set`: mode shell_mode source wallpaper_scheme custom_palette builtin
                community_palette pure_black_dark
USAGE
}

cn45_theme_main() {
    local dry=0 yes=0 live=0 apply=0 repo_arg="" arg
    local -a pos=()
    while (( $# )); do
        arg="$1"; shift
        case "$arg" in
            --dry-run|-n) dry=1 ;;
            --yes|-y)     yes=1 ;;
            --live)       live=1 ;;
            --apply)      apply=1 ;;
            --repo)
                [[ $# -gt 0 ]] || { cn45-log -e "[THEME] --repo requires a directory"; return 2; }
                repo_arg="$1"; shift
                ;;
            --repo=*) repo_arg="${arg#*=}" ;;
            -h|--help|help) _theme_usage; return 0 ;;
            --*) cn45-log -e "[THEME] unknown option: $arg"; _theme_usage >&2; return 2 ;;
            *) pos+=("$arg") ;;
        esac
    done

    local action="${pos[0]:-status}"
    case "$action" in
        status|current) _theme_status ;;
        export)         _theme_export "$dry" "$yes" "$repo_arg" ;;
        reset)          _theme_reset "$dry" "$yes" "$apply" ;;
        apply)          _theme_apply "$dry" ;;
        set)
            if (( ${#pos[@]} != 3 )); then
                cn45-log -e "[THEME] usage: cn45 theme set <key> <value> [--live] [--repo DIR] [--dry-run]"
                return 2
            fi
            _theme_set "${pos[1]}" "${pos[2]}" "$dry" "$live" "$repo_arg"
            ;;
        *)
            cn45-log -e "[THEME] unknown action: $action"
            _theme_usage >&2
            return 2
            ;;
    esac
}
