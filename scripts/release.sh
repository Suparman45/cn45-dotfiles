#!/usr/bin/env bash
# =============================================================================
# CN45 release helper: bump version files, changelog, commit and git tag
# =============================================================================
set -Eeuo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)"
VERSION_FILE="$ROOT/dotfiles/.local/share/cn45/VERSION"
LUA_FILE="$ROOT/dotfiles/.local/share/cn45/hypr/cn45.lua"
README="$ROOT/README.md"
CHANGELOG="$ROOT/changelog.md"

DRY=0 ALLOW_DIRTY=0 NO_COMMIT=0 NO_TAG=0 PUSH=0 FORCE_TAG=0

usage() {
    cat <<'U'
Usage: scripts/release.sh <version> [options]

Bump the cn45 version everywhere and create a git commit + annotated tag.

Options:
  --dry-run        show the plan without changing anything
  --allow-dirty    allow a dirty working tree
  --no-commit      update files only (implies --no-tag)
  --no-tag         commit but do not create the git tag
  --force-tag      replace an existing git tag
  --push           push the commit and tag to origin
  -h, --help       show this help
U
}

say()  { printf '==> %s\n' "$*"; }
warn() { printf '[!] %s\n' "$*" >&2; }
die()  { printf '[x] %s\n' "$*" >&2; exit 1; }

NEW=""
for arg in "$@"; do
    case "$arg" in
        --dry-run) DRY=1 ;;
        --allow-dirty) ALLOW_DIRTY=1 ;;
        --no-commit) NO_COMMIT=1 ;;
        --no-tag) NO_TAG=1 ;;
        --force-tag) FORCE_TAG=1 ;;
        --push) PUSH=1 ;;
        -h|--help) usage; exit 0 ;;
        -*) usage >&2; die "unknown option: $arg" ;;
        *)
            [[ -z "$NEW" ]] || die "multiple versions given: $NEW and $arg"
            NEW="$arg"
            ;;
    esac
done

[[ -n "$NEW" ]] || { usage >&2; exit 2; }
[[ "$NEW" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]] || die "version must look like 1.2 or 1.2.0 (got: $NEW)"
(( NO_COMMIT )) && NO_TAG=1

[[ -r "$VERSION_FILE" ]] || die "missing $VERSION_FILE"
[[ -r "$LUA_FILE" ]] || die "missing $LUA_FILE"
OLD="$(tr -d '[:space:]' < "$VERSION_FILE")"
[[ "$OLD" =~ ^[0-9]+\.[0-9]+(\.[0-9]+)?$ ]] || die "current VERSION is invalid: $OLD"
[[ "$NEW" != "$OLD" ]] || die "version is already $OLD"

if [[ -d "$ROOT/.git" ]] || git -C "$ROOT" rev-parse --git-dir >/dev/null 2>&1; then
    if [[ -n "$(git -C "$ROOT" status --porcelain 2>/dev/null)" ]]; then
        if (( ! DRY && ! ALLOW_DIRTY )); then
            die "working tree is dirty; commit/stash first or pass --allow-dirty"
        elif (( DRY )); then
            warn "working tree is dirty (a real run would need --allow-dirty)"
        fi
    fi
    if git -C "$ROOT" rev-parse -q --verify "refs/tags/v$NEW" >/dev/null 2>&1; then
        if (( ! FORCE_TAG )); then
            die "git tag v$NEW already exists (use --force-tag to replace it)"
        elif (( DRY )); then
            warn "git tag v$NEW exists and would be replaced (--force-tag)"
        fi
    fi
else
    warn "$ROOT is not a git repository; only file updates will be possible"
    (( NO_COMMIT )) || die "cannot commit outside a git repository (use --no-commit)"
fi

old_re="${OLD//./\\.}"
new_block="==================================
Version  $NEW
==================================

### Added
- _TBD_

### Changed
- Version bumped to $NEW

### Fixed
- _TBD_

"

if (( DRY )); then
    say "[dry-run] release v$NEW (current: $OLD)"
    printf '  update %s: %s -> %s\n' "${VERSION_FILE#"$ROOT"/}" "$OLD" "$NEW"
    printf '  update %s: M.version = "%s" -> "%s"\n' "${LUA_FILE#"$ROOT"/}" "$OLD" "$NEW"
    if [[ -r "$README" ]] && grep -Eq "$old_re" "$README"; then
        printf '  update %s: version references %s -> %s\n' "README.md" "$OLD" "$NEW"
    else
        printf '  %s has no %s references to update\n' "README.md" "$OLD"
    fi
    if [[ -r "$CHANGELOG" ]] && grep -qE "^Version[[:space:]]+${NEW//./\\.}([[:space:]]|$)" "$CHANGELOG"; then
        printf '  changelog already has Version %s\n' "$NEW"
    else
        printf '  prepend changelog section: Version %s\n' "$NEW"
    fi
    if (( NO_COMMIT )); then
        printf '  [dry-run] would leave changes uncommitted (--no-commit)\n'
    else
        printf '  [dry-run] would commit "Release v%s"\n' "$NEW"
        if (( NO_TAG )); then
            printf '  [dry-run] would not create git tag (--no-tag)\n'
        else
            printf '  [dry-run] would create annotated tag v%s\n' "$NEW"
            (( PUSH )) && printf '  [dry-run] would push commit and tag to origin\n'
        fi
    fi
    exit 0
fi

# 1. VERSION
tmp="$(mktemp "${VERSION_FILE}.XXXXXX")"
printf '%s\n' "$NEW" > "$tmp"
chmod --reference="$VERSION_FILE" "$tmp" 2>/dev/null || true
mv -- "$tmp" "$VERSION_FILE"

# 2. M.version in cn45.lua
if ! grep -Eq "^M\.version[[:space:]]*=[[:space:]]*\"$old_re\"" "$LUA_FILE"; then
    die "could not find M.version = \"$OLD\" in $LUA_FILE"
fi
tmp="$(mktemp "${LUA_FILE}.XXXXXX")"
sed "s/^M\\.version[[:space:]]*=[[:space:]]*\"$old_re\"/M.version = \"$NEW\"/" "$LUA_FILE" > "$tmp"
chmod --reference="$LUA_FILE" "$tmp" 2>/dev/null || true
mv -- "$tmp" "$LUA_FILE"

# 3. README version mentions (What's new in, cn45 <version>, Version <version>)
if [[ -r "$README" ]]; then
    tmp="$(mktemp "${README}.XXXXXX")"
    sed -E \
        -e "s/(What's new in[[:space:]]+)$old_re([^0-9.]|$)/\\1$NEW\\2/g" \
        -e "s/(cn45[[:space:]]+)$old_re([^0-9.]|$)/\\1$NEW\\2/g" \
        -e "s/(Version[[:space:]]+)$old_re([^0-9.]|$)/\\1$NEW\\2/g" \
        "$README" > "$tmp"
    chmod --reference="$README" "$tmp" 2>/dev/null || true
    mv -- "$tmp" "$README"
fi

# 4. Changelog: prepend a new entry unless one already exists
if [[ ! -e "$CHANGELOG" ]]; then
    printf '%s' "$new_block" > "$CHANGELOG"
elif ! grep -qE "^Version[[:space:]]+${NEW//./\\.}([[:space:]]|$)" "$CHANGELOG"; then
    tmp="$(mktemp "${CHANGELOG}.XXXXXX")"
    { printf '%s' "$new_block"; cat -- "$CHANGELOG"; } > "$tmp"
    chmod --reference="$CHANGELOG" "$tmp" 2>/dev/null || true
    mv -- "$tmp" "$CHANGELOG"
fi

say "Updated VERSION, cn45.lua, README.md and changelog to $NEW"

if (( NO_COMMIT )); then
    say "Skipping commit/tag (--no-commit)"
    exit 0
fi

git -C "$ROOT" add -- README.md changelog.md \
    dotfiles/.local/share/cn45/VERSION dotfiles/.local/share/cn45/hypr/cn45.lua
git -C "$ROOT" commit -m "Release v$NEW"

if (( ! NO_TAG )); then
    if (( FORCE_TAG )); then
        git -C "$ROOT" tag -fa "v$NEW" -m "v$NEW"
    else
        git -C "$ROOT" tag -a "v$NEW" -m "v$NEW"
    fi
    say "Created tag v$NEW"
fi

if (( PUSH )); then
    if (( NO_TAG )); then
        git -C "$ROOT" push origin HEAD
    else
        git -C "$ROOT" push --follow-tags origin HEAD
    fi
    say "Pushed to origin"
fi
say "Release v$NEW complete"
