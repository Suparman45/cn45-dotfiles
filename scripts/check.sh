#!/usr/bin/env bash
# =============================================================================
# CN45 local / CI checks (syntax, shellcheck, isolated smoke tests)
# =============================================================================
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

fail=0
section() { printf '\n== %s ==\n' "$*"; }
ok()      { printf '  ok   %s\n' "$*"; }
bad()     { printf '  FAIL %s\n' "$*" >&2; fail=1; }
skip()    { printf '  skip %s\n' "$*"; }

section "Bash syntax"
while IFS= read -r -d '' f; do
    if bash -n "$f"; then ok "$f"; else bad "$f"; fi
done < <(find install.sh scripts dotfiles/.local/bin dotfiles/.local/share/cn45/lib -type f -print0 | sort -z)

section "Lua syntax"
if command -v luac >/dev/null 2>&1; then
    while IFS= read -r -d '' f; do
        if luac -p "$f"; then ok "$f"; else bad "$f"; fi
    done < <(find dotfiles -type f -name '*.lua' -print0 | sort -z)
else
    skip "luac not installed"
fi

section "Fish syntax"
if command -v fish >/dev/null 2>&1; then
    while IFS= read -r -d '' f; do
        if fish -n "$f"; then ok "$f"; else bad "$f"; fi
    done < <(find dotfiles/.config/fish -type f -name '*.fish' -print0 | sort -z)
else
    skip "fish not installed"
fi

section "ShellCheck (errors only)"
if command -v shellcheck >/dev/null 2>&1; then
    while IFS= read -r -d '' f; do
        if shellcheck -x -S error "$f"; then ok "$f"; else bad "$f"; fi
    done < <(find install.sh scripts dotfiles/.local/bin dotfiles/.local/share/cn45/lib -type f -print0 | sort -z)
else
    skip "shellcheck not installed"
fi

section "Sync manifest"
manifest="dotfiles/.local/share/cn45/sync.manifest"
if [[ -r "$manifest" ]]; then
    while read -r cls rel; do
        [[ -z "$cls" || "$cls" == \#* ]] && continue
        case "$cls" in
            generated|keep|nwg) ;;
            *) bad "unknown manifest class: $cls $rel"; continue ;;
        esac
        if [[ -e "dotfiles/$rel" ]]; then ok "$cls $rel"; else bad "manifest path missing: $rel"; fi
    done < "$manifest"
else
    bad "missing $manifest"
fi

section "Isolated smoke tests"
if [[ -x "$ROOT/tests/smoke.sh" ]]; then
    if "$ROOT/tests/smoke.sh"; then ok "tests/smoke.sh"; else bad "tests/smoke.sh"; fi
else
    bad "tests/smoke.sh missing or not executable"
fi

printf '\n'
if (( fail )); then
    printf 'checks FAILED\n' >&2
    exit 1
fi
printf 'all checks passed\n'
