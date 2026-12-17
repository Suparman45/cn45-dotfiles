#!/usr/bin/env bash
# CN45 -> app2unit bridge. Replaces the old "source app2unit" trick with a plain exec,
# which behaves the same but cannot leak variables into the caller.
# https://github.com/Suparman45

cn45_app2unit() {
    if ! command -v app2unit >/dev/null 2>&1; then
        printf '%s\n' "[cn45] app2unit not found in PATH" >&2
        return 127
    fi
    exec app2unit "$@"
}

# Allow direct execution:  app2unit.sh -s a kitty
if [[ "${BASH_SOURCE[0]}" == "$0" ]]; then
    cn45_app2unit "$@"
fi
