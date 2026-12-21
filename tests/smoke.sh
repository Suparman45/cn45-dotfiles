#!/usr/bin/env bash
# =============================================================================
# CN45 isolated smoke tests (never touches the real $HOME or live theme)
# =============================================================================
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
TMP="$(mktemp -d "${TMPDIR:-/tmp}/cn45-smoke.XXXXXX")"
trap 'rm -rf -- "$TMP"' EXIT

fail=0
pass() { printf '  ok   %s\n' "$*"; }
bad()  { printf '  FAIL %s\n' "$*" >&2; fail=1; }
assert_contains() {
    if grep -qF -- "$2" <<<"$1"; then pass "$3"; else bad "$3 (missing: $2)"; fi
}
assert_not_exists() {
    if [[ ! -e "$1" && ! -L "$1" ]]; then pass "$2"; else bad "$2 (exists: $1)"; fi
}
assert_file_eq() {
    if cmp -s -- "$1" "$2"; then pass "$3"; else bad "$3 ($1 != $2)"; fi
}

make_env() { # <name>
    local base="$TMP/$1"
    mkdir -p "$base/home" "$base/repo"
    cp -a "$ROOT/dotfiles" "$base/repo/dotfiles"
    printf '%s\n' "$base"
}

# Environment wrapper for a temp base directory.
run_cn45() { # <base> <args...>
    local base="$1"; shift
    env -i \
        HOME="$base/home" \
        PATH="$base/repo/dotfiles/.local/bin:/usr/local/bin:/usr/bin:/bin" \
        XDG_CONFIG_HOME="$base/home/.config" \
        XDG_DATA_HOME="$base/home/.local/share" \
        XDG_STATE_HOME="$base/home/.local/state" \
        XDG_CACHE_HOME="$base/home/.cache" \
        CN45_DATA_DIR="$base/repo/dotfiles/.local/share/cn45" \
        CN45_REPO="$base/repo" \
        NOCTALIA_BIN="__missing_noctalia__" \
        TMPDIR="${TMPDIR:-/tmp}" \
        "$base/repo/dotfiles/.local/bin/cn45" "$@"
}

B1="$(make_env sync)"
B2="$(make_env theme)"

echo "-- basic CLI"
out="$(run_cn45 "$B1" version)"
assert_contains "$out" "cn45 $(tr -d '[:space:]' < "$ROOT/dotfiles/.local/share/cn45/VERSION")" "cn45 version"
if run_cn45 "$B1" shell >/dev/null 2>&1; then
    bad "cn45 shell should be rejected"
else
    rc=$?
    if (( rc == 2 )); then pass "cn45 shell rejected (exit 2)"; else bad "cn45 shell exit code=$rc (want 2)"; fi
fi
out="$(run_cn45 "$B1" layout status 2>/dev/null || true)"
if [[ -n "$out" ]]; then pass "cn45 layout status"; else bad "cn45 layout status empty"; fi

echo "-- doctor --json"
set +e
out="$(run_cn45 "$B1" doctor --json 2>/dev/null)"
rc=$?
set -e
if command -v jq >/dev/null 2>&1; then
    if jq -e '.ok and (.warnings >= 0) and (.failed >= 0) and (.checks | type == "array") and (.checks | length > 0)' <<<"$out" >/dev/null 2>&1; then
        pass "doctor json schema (exit $rc)"
    else
        bad "doctor json invalid: $out"
    fi
else
    assert_contains "$out" '"checks"' "doctor json fallback"
fi

echo "-- sync"
out="$(run_cn45 "$B1" sync status)"
assert_contains "$out" "MISS  .bashrc" "sync status detects missing managed file"
out="$(run_cn45 "$B1" sync --to-live --dry-run)"
assert_contains "$out" "would sync repo -> live" "sync to-live dry-run"
assert_not_exists "$B1/home/.bashrc" "sync dry-run made no changes"
out="$(run_cn45 "$B1" sync --to-live --yes)"
assert_contains "$out" "Synced" "sync to-live"
assert_file_eq "$B1/home/.bashrc" "$B1/repo/dotfiles/.bashrc" "managed file copied to live"
assert_not_exists "$B1/home/.config/alacritty/themes/noctalia.toml" "generated file excluded"
assert_not_exists "$B1/home/.config/hypr/monitors.lua" "keep file excluded"
out="$(run_cn45 "$B1" sync status)"
assert_contains "$out" "0 differ, 0 missing" "sync status clean after to-live"

printf '\n# live edit\n' >> "$B1/home/.bashrc"
out="$(run_cn45 "$B1" sync --from-live --dry-run)"
assert_contains "$out" "would sync live -> repo" "sync from-live dry-run"
if grep -q '# live edit' "$B1/repo/dotfiles/.bashrc"; then bad "from-live dry-run changed repo"; else pass "from-live dry-run untouched"; fi
run_cn45 "$B1" sync --from-live --yes >/dev/null
if grep -q '# live edit' "$B1/repo/dotfiles/.bashrc"; then pass "sync from-live copied to repo"; else bad "sync from-live did not update repo"; fi
out="$(run_cn45 "$B1" sync --link --dry-run)"
assert_contains "$out" "would sync live -> symlink to repo" "sync link dry-run"
if [[ -L "$B1/home/.bashrc" ]]; then bad "link dry-run created symlink"; else pass "link dry-run no symlink"; fi
run_cn45 "$B1" sync --link --yes >/dev/null
if [[ -L "$B1/home/.bashrc" ]] && [[ "$(readlink -f "$B1/home/.bashrc")" == "$(readlink -f "$B1/repo/dotfiles/.bashrc")" ]]; then
    pass "sync link replaces live file with symlink"
else
    bad "sync link did not create symlink"
fi
out="$(run_cn45 "$B1" sync status)"
assert_contains "$out" "0 differ, 0 missing" "sync status clean after link"

echo "-- theme"
mkdir -p "$B2/home/.config/noctalia" "$B2/home/.local/state/noctalia" \
    "$B2/home/.config/alacritty/themes"
cp "$B2/repo/dotfiles/.config/noctalia/theme.toml" "$B2/home/.config/noctalia/theme.toml"
cp "$B2/repo/dotfiles/.config/alacritty/themes/noctalia.toml" \
    "$B2/home/.config/alacritty/themes/noctalia.toml"
cat > "$B2/home/.local/state/noctalia/settings.toml" <<'EOF'
config_version = 20

[audio]
colorize_icons = true

[theme]
builtin = "Dracula"
source = "builtin"

[theme.templates]
builtin_ids = ["umbriel", "kitty"]

[bar.default]
background_opacity = 0.0
EOF

out="$(run_cn45 "$B2" theme status)"
assert_contains "$out" "Declarative theme:" "theme status header"
assert_contains "$out" '[theme] override present' "theme status detects override"
assert_contains "$out" 'builtin = "Dracula"' "theme status shows override values"

out="$(run_cn45 "$B2" theme set mode light --dry-run)"
assert_contains "$out" "[dry-run] mode: dark -> light" "theme set dry-run"
if grep -q '^mode = "light"' "$B2/repo/dotfiles/.config/noctalia/theme.toml"; then
    bad "theme set dry-run changed file"
else
    pass "theme set dry-run untouched"
fi
run_cn45 "$B2" theme set mode light >/dev/null
if grep -q '^mode = "light"' "$B2/repo/dotfiles/.config/noctalia/theme.toml"; then
    pass "theme set updates repo theme.toml"
else
    bad "theme set did not update theme.toml"
fi
run_cn45 "$B2" theme set pure_black_dark false >/dev/null
if grep -q '^pure_black_dark = false$' "$B2/repo/dotfiles/.config/noctalia/theme.toml"; then
    pass "theme set boolean stays unquoted"
else
    bad "theme set boolean unquoted check failed"
fi
if run_cn45 "$B2" theme set bogus value >/dev/null 2>&1; then
    bad "theme set accepted invalid key"
else
    pass "theme set rejects invalid key"
fi
out="$(run_cn45 "$B2" theme apply --dry-run)"
assert_contains "$out" "msg templates-apply" "theme apply dry-run"

printf '\n# live generated edit\n' >> "$B2/home/.config/alacritty/themes/noctalia.toml"
out="$(run_cn45 "$B2" theme export --dry-run)"
assert_contains "$out" "UPDATE .config/alacritty/themes/noctalia.toml" "theme export dry-run plan"
run_cn45 "$B2" theme export --yes >/dev/null
if grep -q '# live generated edit' "$B2/repo/dotfiles/.config/alacritty/themes/noctalia.toml"; then
    pass "theme export snapshots live generated files"
else
    bad "theme export did not update repo snapshot"
fi

out="$(run_cn45 "$B2" theme reset --dry-run)"
assert_contains "$out" "builtin = \"Dracula\"" "theme reset dry-run preview"
if grep -q '^\[theme\]' "$B2/home/.local/state/noctalia/settings.toml"; then
    pass "theme reset dry-run untouched"
else
    bad "theme reset dry-run changed settings"
fi
run_cn45 "$B2" theme reset --yes >/dev/null
if grep -qE '^[[:space:]]*\[theme' "$B2/home/.local/state/noctalia/settings.toml"; then
    bad "theme reset left [theme] sections"
else
    pass "theme reset removes [theme] sections"
fi
if grep -q '^\[audio\]' "$B2/home/.local/state/noctalia/settings.toml" && grep -q '^\[bar.default\]' "$B2/home/.local/state/noctalia/settings.toml"; then
    pass "theme reset preserves other sections"
else
    bad "theme reset damaged settings.toml"
fi
if find "$B2/home/.local/state/cn45/backups" -name 'theme-reset_*.toml' -print -quit 2>/dev/null | grep -q .; then
    pass "theme reset creates backup"
else
    bad "theme reset backup missing"
fi

printf '\n'
if (( fail )); then
    printf 'smoke tests FAILED\n' >&2
    exit 1
fi
printf 'smoke tests passed\n'
