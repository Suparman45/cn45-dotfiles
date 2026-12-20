#!/usr/bin/env bash
# cn45 package & kernel helpers (cn45 install|update|remove|boreup)

if [[ -n "${_CN45_SHELL_LOADED:-}" ]]; then
    return 0
fi
_CN45_SHELL_LOADED=1

# Run a package manager command without word-splitting the command line.
_cn45_shell_pkg() {
    local -a cmd
    if command -v paru >/dev/null 2>&1; then
        cmd=(paru)
    elif command -v yay >/dev/null 2>&1; then
        cmd=(yay)
    elif (( EUID == 0 )); then
        cmd=(pacman)
    else
        cmd=(sudo pacman)
    fi
    "${cmd[@]}" "$@"
}

cn45_shell_main() {
    local action="${1:-help}"
    shift $(( $# ? 1 : 0 ))

    case "$action" in
        install|-i)
            if [[ "$#" -eq 0 ]]; then
                printf '[cn45] install requires at least one package name\n' >&2
                return 2
            fi
            _cn45_shell_pkg -S --needed "$@"
            ;;
        update|-U)
            _cn45_shell_pkg -Syu
            ;;
        remove|-r)
            if [[ "$#" -eq 0 ]]; then
                printf '[cn45] remove requires at least one package name\n' >&2
                return 2
            fi
            _cn45_shell_pkg -Rns "$@"
            ;;
        boreup)
            local val="${1:-1}"
            local -a sysctl_cmd=(sysctl)
            case "$val" in
                0|1)
                    (( EUID == 0 )) || sysctl_cmd=(sudo sysctl)
                    "${sysctl_cmd[@]}" -w "kernel.sched_bore=$val"
                    ;;
                *)
                    printf '[cn45] boreup expects 0 or 1, got: %s\n' "$val" >&2
                    return 2
                    ;;
            esac
            ;;
        help|-h|--help)
            cat <<'SHELL_USAGE'
Usage: cn45 <action> [args]

  install, -i <pkg...>   install packages (paru/yay/pacman)
  update,  -U            update system packages
  remove,  -r <pkg...>   remove packages and unused dependencies
  boreup   [0|1]         set kernel.sched_bore (default: 1)
SHELL_USAGE
            ;;
        *)
            printf '[cn45] unknown action: %s\n' "$action" >&2
            return 2
            ;;
    esac
}
