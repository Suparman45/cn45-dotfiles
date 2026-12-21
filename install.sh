#!/usr/bin/env bash
# CN45 Dotfiles installer (Arch Linux). Run as a regular user.
set -euo pipefail

ROOT="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)"
SRC="$ROOT/dotfiles"
BACKUPS="${XDG_STATE_HOME:-$HOME/.local/state}/cn45/backups"
DRY=0 PKGS=1 APPS=1 SERVICES=1 YES=0 RESTORE=0
CHAOTIC=1 AUR_HELPER=paru
CHAOTIC_KEY=3056513887B78AEB
CHAOTIC_URL=https://cdn-mirror.chaotic.cx/chaotic-aur

usage() { cat <<'U'
./install.sh [options]
  --dry-run       show the plan without changing anything
  --no-packages   install configuration only
  --no-apps       skip applications (kitty, firefox, thunar, ...)
  --no-chaotic    do not add the Chaotic-AUR repo
  --helper=NAMA   AUR helper to install: paru (default) or yay
  --no-services   do not enable systemd services / i2c
  --yes           no confirmation prompts
  --restore       restore files from the latest backup
U
}
for a in "$@"; do case "$a" in
    --dry-run) DRY=1 ;; --no-packages) PKGS=0 ;; --no-apps) APPS=0 ;;
    --no-services) SERVICES=0 ;; --no-chaotic) CHAOTIC=0 ;; --helper=paru|--helper=yay) AUR_HELPER="${a#*=}" ;;
    --yes|-y) YES=1 ;; --restore) RESTORE=1 ;;
    -h|--help) usage; exit 0 ;; *) usage >&2; exit 2 ;;
esac; done

say()  { printf '\033[1;36m==>\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[!]\033[0m %s\n' "$*" >&2; }
run()  { if (( DRY )); then echo "    [dry-run] $*"; else "$@"; fi; }
[[ $EUID -ne 0 ]] || { warn "Do not run with sudo/root."; exit 1; }

restore() {
    local last
    last="$(ls -1d "$BACKUPS"/*/ 2>/dev/null | sort | tail -n1)" || true
    [[ -n "$last" ]] || { warn "No backup found."; exit 1; }
    say "Restoring from $last"
    while IFS=$'\t' read -r state rel; do
        if [[ "$state" == new ]]; then run rm -f -- "$HOME/$rel"
        else run mkdir -p -- "$(dirname -- "$HOME/$rel")"; run cp -a --remove-destination -- "${last}files/$rel" "$HOME/$rel"; fi
    done < "${last}manifest.tsv"
    run mv -- "${last%/}" "${last%/}.restored"
    say "Done."
}
if (( RESTORE )); then restore; exit 0; fi

setup_chaotic() {
    command -v pacman >/dev/null || return 0
    [[ "$(uname -m)" == x86_64 ]] || { warn "Skipping Chaotic-AUR: not x86_64."; return 0; }
    if grep -q '^\[chaotic-aur\]' /etc/pacman.conf; then say "Chaotic-AUR is already enabled."; return 0; fi
    say "Adding the Chaotic-AUR repo (third-party, binary packages)"
    run sudo pacman-key --recv-key "$CHAOTIC_KEY" --keyserver keyserver.ubuntu.com
    run sudo pacman-key --lsign-key "$CHAOTIC_KEY"
    run sudo pacman -U --needed "$CHAOTIC_URL/chaotic-keyring.pkg.tar.zst" "$CHAOTIC_URL/chaotic-mirrorlist.pkg.tar.zst"
    if (( DRY )); then
        echo "    [dry-run] add [chaotic-aur] to /etc/pacman.conf"
    else
        printf '\n[chaotic-aur]\nInclude = /etc/pacman.d/chaotic-mirrorlist\n' | sudo tee -a /etc/pacman.conf >/dev/null
    fi
    run sudo pacman -Syu
}

install_aur_helper() {
    command -v pacman >/dev/null || return 0
    local h dir
    for h in paru yay; do
        if command -v "$h" >/dev/null; then say "AUR helper already installed: $h"; return 0; fi
    done
    say "Installing AUR helper: $AUR_HELPER"
    run sudo pacman -S --needed git base-devel
    # if available in a repo (e.g. Chaotic-AUR), no build is needed
    if pacman -Si "$AUR_HELPER" >/dev/null 2>&1; then
        run sudo pacman -S --needed "$AUR_HELPER"
        return 0
    fi
    if (( DRY )); then echo "    [dry-run] build $AUR_HELPER from the AUR (makepkg -si)"; return 0; fi
    dir="$(mktemp -d)"
    git clone "https://aur.archlinux.org/$AUR_HELPER.git" "$dir/$AUR_HELPER"
    (cd "$dir/$AUR_HELPER" && makepkg -si)
    rm -rf -- "$dir"
}

install_packages() {
    command -v pacman >/dev/null || { warn "Not Arch: skipping packages."; return 0; }
    local -a want=() repo=() aur=() failed=()
    local p helper=""
    mapfile -t want < <(cat "$ROOT/packages/core.txt" "$ROOT/packages/theme.txt")
    if (( APPS )); then mapfile -t -O "${#want[@]}" want < "$ROOT/packages/apps.txt"; fi
    for p in "${want[@]}"; do
        pacman -Qq "$p" >/dev/null 2>&1 && continue
        if pacman -Si "$p" >/dev/null 2>&1; then repo+=("$p"); else aur+=("$p"); fi
    done
    if (( ${#repo[@]} )); then
        say "Repo packages: ${repo[*]}"
        run sudo pacman -Syu --needed "${repo[@]}"
    fi
    (( ${#aur[@]} )) || return 0
    for p in paru yay; do command -v "$p" >/dev/null && { helper="$p"; break; }; done
    if [[ -z "$helper" ]] && (( DRY )); then helper="$AUR_HELPER"; fi
    if [[ -z "$helper" ]]; then
        warn "paru/yay is required for AUR packages: ${aur[*]}"; return 0
    fi
    say "AUR packages (review their PKGBUILDs): ${aur[*]}"
    for p in "${aur[@]}"; do run "$helper" -S --needed "$p" || failed+=("$p"); done
    (( ${#failed[@]} == 0 )) || warn "Failed to install: ${failed[*]}"
}

# Machine-specific files: do not overwrite if they already exist
KEEP=" .config/hypr/monitors.lua .config/hypr/workspaces.lua .config/hypr/noctalia.lua .config/noctalia/.face "
# Old files replaced by Noctalia
OBSOLETE=(.config/hypr/hypridle.conf .config/hypr/hyprsunset.conf .config/noctalia/user-templates.toml
    .local/bin/cn45-kvantum .config/noctalia/templates/kvantum-colors.ini)

STAMP="$(date +%Y%m%d_%H%M%S)_$$"
DEST="$BACKUPS/$STAMP"

backup() { # <relative path>
    (( DRY )) && return 0
    mkdir -p "$DEST/files/$(dirname -- "$1")"
    if [[ -e "$HOME/$1" || -L "$HOME/$1" ]]; then
        cp -a -- "$HOME/$1" "$DEST/files/$1"; printf 'old\t%s\n' "$1" >> "$DEST/manifest.tsv"
    else
        printf 'new\t%s\n' "$1" >> "$DEST/manifest.tsv"
    fi
}

deploy() {
    local f rel
    say "Copying configuration (backup: $DEST)"
    while IFS= read -r -d '' f; do
        rel="${f#"$SRC"/}"
        if [[ "$KEEP" == *" $rel "* && -e "$HOME/$rel" ]]; then echo "    kept: $rel"; continue; fi
        # already configured with nwg-look: do not overwrite the user's choices
        if [[ -d "${XDG_DATA_HOME:-$HOME/.local/share}/nwg-look" && -e "$HOME/$rel" ]]; then
            case "$rel" in
                .config/gtk-?.0/settings.ini|.gtkrc-2.0|.icons/default/index.theme) echo "    kept (nwg-look): $rel"; continue ;;
            esac
        fi
        if (( DRY )); then echo "    [dry-run] $rel"; continue; fi
        backup "$rel"
        mkdir -p -- "$(dirname -- "$HOME/$rel")"
        # --remove-destination: replaces an old symlink without overwriting its target
        cp --remove-destination -- "$f" "$HOME/$rel"
        case "$rel" in
            .local/bin/*) chmod 755 "$HOME/$rel" ;;
            .config/qt?ct/*|.gtkrc-2.0) sed -i "s|@HOME@|$HOME|g" "$HOME/$rel" ;;
        esac
    done < <(find "$SRC" -type f -print0)

    for rel in "${OBSOLETE[@]}"; do
        [[ -e "$HOME/$rel" ]] || continue
        say "Removing old file: $rel"
        backup "$rel"; run rm -f -- "$HOME/$rel"
    done
    # remove Noctalia GTK colors from a previous install so the nwg-look theme applies
    for rel in .config/gtk-3.0/gtk.css .config/gtk-4.0/gtk.css; do
        [[ -f "$HOME/$rel" && ! -L "$HOME/$rel" ]] && grep -q 'noctalia\.css' "$HOME/$rel" || continue
        backup "$rel"
        run sed -i '/noctalia\.css/d' "$HOME/$rel"
        (( DRY )) || grep -q '[^[:space:]]' "$HOME/$rel" || rm -f -- "$HOME/$rel"
    done
    run mkdir -p "$HOME/Pictures/wallpapers" "$HOME/Pictures/Screenshots" "$HOME/.config/cn45/hypr.d"
    # Remember the repo location so `cn45 sync` / `cn45 theme` work from anywhere.
    if (( ! DRY )); then
        mkdir -p -- "${XDG_STATE_HOME:-$HOME/.local/state}/cn45"
        printf '%s\n' "$ROOT" > "${XDG_STATE_HOME:-$HOME/.local/state}/cn45/repo-root"
    else
        echo "    [dry-run] record repo root ${XDG_STATE_HOME:-$HOME/.local/state}/cn45/repo-root -> $ROOT"
    fi
}

services() {
    command -v systemctl >/dev/null || return 0
    local s
    for s in NetworkManager bluetooth power-profiles-daemon; do
        run sudo systemctl enable --now "$s.service" || warn "Failed to enable service $s"
    done
    # external monitor brightness (DDC/CI)
    run sudo modprobe i2c-dev || warn "failed to load the i2c-dev module"
    run sudo sh -c 'echo i2c-dev > /etc/modules-load.d/i2c-dev.conf' || true
    if getent group i2c >/dev/null; then run sudo usermod -aG i2c "$USER"; fi
}

if (( ! YES && ! DRY )); then
    read -r -p "Install CN45 Dotfiles to $HOME? [y/N] " ans
    [[ "$ans" =~ ^[Yy]$ ]] || exit 0
fi
if (( PKGS )); then
    if (( CHAOTIC )); then setup_chaotic; fi
    install_aur_helper
    install_packages
fi
deploy
(( SERVICES )) && services
(( DRY )) || "$HOME/.local/bin/cn45" kvantum || warn "Kvantum theme not built yet (Noctalia will create it at login)"
say "Done. Log out, then select the session 'Hyprland (uwsm-managed)'."
say "After logging in: noctalia msg templates-apply && cn45 doctor"
