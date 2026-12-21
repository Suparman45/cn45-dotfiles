#!/usr/bin/env bash
# =============================================================================
# CN45 Sync: compare / synchronize dotfiles repo <-> live $HOME
# https://github.com/Suparman45
# =============================================================================

if [[ -n "${_CN45_SYNC_LOADED:-}" ]]; then return 0; fi
_CN45_SYNC_LOADED=1

# Resolve the dotfiles repository root. Order: explicit arg, CN45_REPO,
# ~/.local/state/cn45/repo-root (written by install.sh), current directory.
# Echoes the path and returns 0 when a valid repo is found. Pass "quiet" as
# the second argument to suppress the error log.
cn45_repo_root() {
    local explicit="${1:-}" quiet="${2:-0}" state_file="$XDG_STATE_HOME/cn45/repo-root" cand
    local -a candidates=()
    [[ -n "$explicit" ]] && candidates+=("$explicit")
    [[ -n "${CN45_REPO:-}" ]] && candidates+=("$CN45_REPO")
    candidates+=("$state_file")
    candidates+=("$PWD")

    local c
    for c in "${candidates[@]}"; do
        if [[ "$c" == "$state_file" ]]; then
            [[ -r "$c" ]] || continue
            IFS= read -r cand < "$c" || continue
        else
            cand="$c"
        fi
        [[ -n "$cand" ]] || continue
        cand="${cand%/}"
        if [[ -r "$cand/dotfiles/.local/share/cn45/VERSION" && -d "$cand/dotfiles" ]]; then
            ( cd -- "$cand" && pwd )
            return 0
        fi
    done
    if [[ "$quiet" != 1 ]]; then
        cn45-log -e "[SYNC] dotfiles repo not found (use --repo DIR or set CN45_REPO)"
    fi
    return 1
}

_sync_manifest_path() {
    printf '%s\n' "$1/dotfiles/.local/share/cn45/sync.manifest"
}

# Load manifest into the associative array CLASS_BY_REL (global on purpose so
# bash >= 4.3 associative arrays work without nameref tricks).
_sync_load_manifest() {
    local repo="$1" manifest cls rel
    manifest="$(_sync_manifest_path "$repo")"
    declare -gA CLASS_BY_REL=()
    if [[ ! -r "$manifest" ]]; then
        cn45-log -e "[SYNC] manifest not found: $manifest"
        return 1
    fi
    while IFS=' ' read -r cls rel; do
        [[ -z "$cls" || "$cls" == \#* ]] && continue
        case "$cls" in
            generated|keep|nwg) CLASS_BY_REL["$rel"]="$cls" ;;
            *) cn45-log -w "[SYNC] ignoring unknown manifest class '$cls' for $rel" ;;
        esac
    done < "$manifest"
    return 0
}

_sync_class() {
    local rel="$1"
    printf '%s\n' "${CLASS_BY_REL[$rel]:-managed}"
}

_sync_manifest_files() {
    # List repository files (relative to dotfiles/) sorted, excluding the
    # manifest itself from the managed set? It is a managed dotfile too.
    local repo="$1"
    ( cd -- "$repo/dotfiles" && find . -type f -print | sed 's|^\./||' | LC_ALL=C sort )
}

_sync_is_template() { # true when a portable config still uses the @HOME@ placeholder
    local repo="$1" rel="$2"
    case "$rel" in
        .config/qt?ct/*|.gtkrc-2.0)
            grep -q '@HOME@' "$repo/dotfiles/$rel" 2>/dev/null
            ;;
        *) return 1 ;;
    esac
}

_sync_diff_status() {
    local repo="$1" rel="$2"
    if [[ ! -e "$HOME/$rel" && ! -L "$HOME/$rel" ]]; then
        printf 'missing\n'
    elif ! cmp -s -- "$repo/dotfiles/$rel" "$HOME/$rel"; then
        printf 'diff\n'
    else
        printf 'same\n'
    fi
}

_sync_backup_live() {
    local rel="$1" backup_root="$2" dest="$2/files/$1"
    mkdir -p -- "$(dirname -- "$dest")"
    if [[ -e "$HOME/$rel" || -L "$HOME/$rel" ]]; then
        cp -a -- "$HOME/$rel" "$dest"
        printf 'old\t%s\n' "$rel" >> "$backup_root/manifest.tsv"
    else
        printf 'new\t%s\n' "$rel" >> "$backup_root/manifest.tsv"
    fi
}

_sync_copy_to_live() {
    local repo="$1" rel="$2" src="$1/dotfiles/$2" dst="$HOME/$2"
    mkdir -p -- "$(dirname -- "$dst")"
    cp --remove-destination -- "$src" "$dst"
    case "$rel" in
        .local/bin/*) chmod 755 -- "$dst" ;;
        .config/qt?ct/*|.gtkrc-2.0) sed -i "s|@HOME@|$HOME|g" "$dst" ;;
    esac
}

_sync_copy_from_live() {
    local repo="$1" rel="$2" src="$HOME/$2" dst="$1/dotfiles/$2"
    mkdir -p -- "$(dirname -- "$dst")"
    cp --remove-destination -- "$src" "$dst"
    case "$rel" in
        .config/qt?ct/*|.gtkrc-2.0) sed -i "s|$HOME|@HOME@|g" "$dst" ;;
    esac
}

_sync_link_to_live() {
    local repo="$1" rel="$2" src="$1/dotfiles/$2" dst="$HOME/$2"
    mkdir -p -- "$(dirname -- "$dst")"
    if [[ -d "$dst" && ! -L "$dst" ]]; then
        cn45-log -e "[SYNC] refusing to replace directory with symlink: $dst"
        return 1
    fi
    rm -f -- "$dst"
    ln -s -- "$src" "$dst"
}

_sync_confirm() {
    local prompt="$1" yes="${2:-0}" dry="${3:-0}" ans=""
    (( dry || yes )) && return 0
    if [[ -t 0 ]]; then
        read -r -p "$prompt [y/N] " ans || true
        [[ "$ans" =~ ^[Yy]$ ]]
        return $?
    fi
    printf '[cn45] %s: re-run with --yes (no terminal)\n' "$prompt" >&2
    return 1
}

_sync_usage() {
    cat <<'USAGE'
Usage: cn45 sync [status|--to-live|--from-live|--link] [options]

Compare or synchronize the dotfiles repo with the live $HOME.

  (default), status   show drift between repo and live
  --to-live           copy managed files from repo -> live (backs up live)
  --from-live         copy live files from live -> repo
  --link              replace live managed files with symlinks to repo

Options:
  --dry-run            show the plan without changing anything
  --include-generated  include Noctalia template outputs (manifest: generated)
  --yes, -y            skip the confirmation prompt
  --repo DIR           dotfiles repo root (default: CN45_REPO, state file, $PWD)

Machine-specific (keep) and nwg-look (nwg) files are always skipped.
USAGE
}

cn45_sync_main() {
    local action="" dry=0 yes=0 include_gen=0 repo_arg="" mode=status arg
    while (( $# )); do
        arg="$1"; shift
        case "$arg" in
            status)              mode=status ;;
            --to-live|to-live)   mode=to-live; action=to-live ;;
            --from-live|from-live) mode=from-live; action=from-live ;;
            --link)              mode=link; action=link ;;
            --dry-run|-n)        dry=1 ;;
            --include-generated) include_gen=1 ;;
            --yes|-y)            yes=1 ;;
            --repo)
                [[ $# -gt 0 ]] || { cn45-log -e "[SYNC] --repo requires a directory"; return 2; }
                repo_arg="$1"; shift
                ;;
            --repo=*) repo_arg="${arg#*=}" ;;
            -h|--help|help) _sync_usage; return 0 ;;
            *) cn45-log -e "[SYNC] unknown option: $arg"; _sync_usage >&2; return 2 ;;
        esac
    done
    mode="${action:-$mode}"

    local repo
    repo="$(cn45_repo_root "$repo_arg")" || return 1
    _sync_load_manifest "$repo" || return 1

    local -a files=()
    mapfile -t files < <(_sync_manifest_files "$repo")

    local -a changes=() skipped=()
    local rel cls st changed=0 gen_diff=0 gen_missing=0
    local managed_total=0 gen_total=0 keep_count=0 nwg_count=0
    local missing=0 diff=0 same=0

    for rel in "${files[@]}"; do
        cls="$(_sync_class "$rel")"
        case "$cls" in
            keep) keep_count=$((keep_count + 1)); continue ;;
            nwg)  nwg_count=$((nwg_count + 1)); continue ;;
        esac
        if [[ "$cls" == generated ]]; then
            gen_total=$((gen_total + 1))
            if (( ! include_gen )); then
                st="$(_sync_diff_status "$repo" "$rel")"
                case "$st" in
                    diff)    gen_diff=$((gen_diff + 1)) ;;
                    missing) gen_missing=$((gen_missing + 1)) ;;
                esac
                continue
            fi
        fi
        managed_total=$((managed_total + 1))
        st="$(_sync_diff_status "$repo" "$rel")"
        case "$st" in
            diff)    diff=$((diff + 1)); changes+=("diff:$rel") ;;
            missing) missing=$((missing + 1)); changes+=("missing:$rel") ;;
            same)    same=$((same + 1)) ;;
        esac
    done

    if [[ "$mode" == status ]]; then
        printf 'Repo: %s\nLive: %s\n\n' "$repo" "$HOME"
        for rel in "${files[@]}"; do
            cls="$(_sync_class "$rel")"
            [[ "$cls" == keep || "$cls" == nwg ]] && continue
            if [[ "$cls" == generated ]] && (( ! include_gen )); then continue; fi
            st="$(_sync_diff_status "$repo" "$rel")"
            case "$st" in
                diff)    printf '  DIFF  %s\n' "$rel" ;;
                missing) printf '  MISS  %s\n' "$rel" ;;
            esac
        done
        if (( managed_total == 0 || diff + missing > 0 )); then :; else printf '  (no managed drift)\n'; fi
        printf '\nManaged: %s files, %s differ, %s missing\n' "$managed_total" "$diff" "$missing"
        if (( include_gen )); then
            printf 'Generated: included above (%s files)\n' "$gen_total"
        else
            printf 'Generated (excluded): %s differ, %s missing of %s\n' "$gen_diff" "$gen_missing" "$gen_total"
        fi
        printf 'Skipped: %s keep, %s nwg\n' "$keep_count" "$nwg_count"
        return 0
    fi

    # Plan the requested action. --to-live/--from-live only touch files that
    # differ; --link links every managed file that is not already a symlink to
    # its repo copy (generated files are never linked).
    local -a plan=()
    local item r
    if [[ "$mode" == link ]]; then
        for r in "${files[@]}"; do
            cls="$(_sync_class "$r")"
            case "$cls" in keep|nwg|generated) continue ;; esac
            if _sync_is_template "$repo" "$r"; then
                skipped+=("$r (@HOME@ template)")
                continue
            fi
            if [[ -L "$HOME/$r" && "$(readlink -f -- "$HOME/$r" 2>/dev/null)" == "$(readlink -f -- "$repo/dotfiles/$r" 2>/dev/null)" ]]; then
                continue
            fi
            if [[ -e "$HOME/$r" || -L "$HOME/$r" ]]; then
                plan+=("existing:$r")
            else
                plan+=("missing:$r")
            fi
        done
    else
        for item in "${changes[@]}"; do
            st="${item%%:*}"
            r="${item#*:}"
            cls="$(_sync_class "$r")"
            if [[ "$cls" == generated ]] && (( ! include_gen )); then continue; fi
            if [[ "$mode" == from-live && "$st" == missing ]]; then continue; fi
            plan+=("$st:$r")
        done
    fi

    if (( ${#plan[@]} == 0 )); then
        if [[ "$mode" == link ]]; then
            printf 'Nothing to link (all managed files already symlink to the repo)\n'
        else
            printf 'Nothing to do for %s (%s managed files up to date)\n' "$mode" "$managed_total"
        fi
        (( ${#skipped[@]} )) && printf 'Skipped: %s\n' "${skipped[*]}"
        return 0
    fi

    local label="$mode"
    case "$mode" in
        to-live)   label="repo -> live" ;;
        from-live) label="live -> repo" ;;
        link)      label="live -> symlink to repo" ;;
    esac
    printf '%s %s (%s file(s)):\n' "$([[ $dry == 1 ]] && printf '[dry-run] would sync' || printf 'Sync')" "$label" "${#plan[@]}"
    for item in "${plan[@]}"; do
        st="${item%%:*}"
        r="${item#*:}"
        if [[ "$mode" == link ]]; then
            if [[ "$st" == missing ]]; then
                printf '  LINK   %s\n' "$r"
            elif [[ -L "$HOME/$r" ]]; then
                printf '  RELINK %s\n' "$r"
            else
                printf '  LINK   %s (backup existing)\n' "$r"
            fi
        else
            printf '  %-5s %s\n' "$([[ "$st" == missing ]] && printf 'COPY ' || printf 'UPDATE')" "$r"
        fi
    done

    (( ${#skipped[@]} )) && printf 'Skipped: %s\n' "${skipped[*]}"
    printf '\n'
    _sync_confirm "Apply ${#plan[@]} change(s) ($label)?" "$yes" "$dry" || return 0
    if (( dry )); then
        printf '[dry-run] no files changed\n'
        return 0
    fi

    local backup_root="" changed_count=0
    if [[ "$mode" == to-live || "$mode" == link ]]; then
        backup_root="$XDG_STATE_HOME/cn45/backups/sync_$(date +%Y%m%d_%H%M%S)_$$"
    fi

    for item in "${plan[@]}"; do
        r="${item#*:}"
        case "$mode" in
            to-live)
                [[ -n "$backup_root" ]] && _sync_backup_live "$r" "$backup_root"
                _sync_copy_to_live "$repo" "$r" || return 1
                ;;
            from-live)
                _sync_copy_from_live "$repo" "$r" || return 1
                ;;
            link)
                [[ -n "$backup_root" ]] && _sync_backup_live "$r" "$backup_root"
                _sync_link_to_live "$repo" "$r" || return 1
                ;;
        esac
        changed_count=$((changed_count + 1))
    done

    printf 'Synced %s file(s) (%s).\n' "$changed_count" "$label"
    if [[ -n "$backup_root" && -e "$backup_root/manifest.tsv" ]]; then
        printf 'Backup: %s\n' "$backup_root"
    fi
    return 0
}
