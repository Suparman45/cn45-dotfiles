#!/usr/bin/env bash
# cn45 shell: package & kernel helpers

_cn45_pkg_cmd() {
    if command -v paru >/dev/null 2>&1; then
        printf '%s\n' "paru"
    elif command -v yay >/dev/null 2>&1; then
        printf '%s\n' "yay"
    else
        printf '%s\n' "sudo pacman"
    fi
}

cn45_shell_main() {
    local action="${1:-help}"
    shift $(( $# ? 1 : 0 ))

    local pkg_cmd
    case "$action" in
        install|-i)
            if [ "$#" -eq 0 ]; then
                printf '[cn45 shell] install requires at least one package name\n' >&2
                return 2
            fi
            pkg_cmd="$(_cn45_pkg_cmd)"
            $pkg_cmd -S --needed "$@"
            ;;
        update|-U)
            pkg_cmd="$(_cn45_pkg_cmd)"
            $pkg_cmd -Syu
            ;;
        remove|-r)
            if [ "$#" -eq 0 ]; then
                printf '[cn45 shell] remove requires at least one package name\n' >&2
                return 2
            fi
            pkg_cmd="$(_cn45_pkg_cmd)"
            $pkg_cmd -Rns "$@"
            ;;
        boreup)
            local val="${1:-1}"
            case "$val" in
                0|1) sudo sysctl -w "kernel.sched_bore=$val" ;;
                *)
                    printf '[cn45 shell] boreup expects 0 or 1, got: %s\n' "$val" >&2
                    return 2
                    ;;
            esac
            ;;
        help|-h|--help)
            cat <<'SHELL_USAGE'
Usage: cn45 shell <subcommand> [args]

  install, -i <pkg...>   install packages (paru/yay/pacman)
  update,  -U            update system packages
  remove,  -r <pkg...>   remove packages and unused dependencies
  boreup   [0|1]         set kernel.sched_bore (default: 1)
SHELL_USAGE
            ;;
        *)
            printf '[cn45 shell] unknown subcommand: %s\n' "$action" >&2
            return 2
            ;;
    esac
}
