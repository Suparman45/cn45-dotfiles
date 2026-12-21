==================================
Version  1.2
==================================

### Added
- `cn45 sync [status|--to-live|--from-live|--link]` for comparing and synchronizing the dotfiles repo with live `$HOME`
- `dotfiles/.local/share/cn45/sync.manifest` classifying managed, generated (Noctalia outputs), machine-specific (`keep`) and nwg-look (`nwg`) files
- `cn45 theme [status|export|reset|apply|set]` to inspect declarative vs live theme state, snapshot live theme outputs to the repo, remove `[theme]` overrides and update `theme.toml` keys
- `cn45 doctor --json` plus version consistency checks (`VERSION`, `M.version`, repo version, README mention)
- `install.sh` records the repo root in `~/.local/state/cn45/repo-root` for `cn45 sync` / `cn45 theme`
- `scripts/release.sh` release helper (bump VERSION/M.version/README/changelog, commit, tag, optional push)
- `scripts/check.sh`, `tests/smoke.sh` isolated smoke tests and `.github/workflows/ci.yml` CI workflow

### Changed
- Version bumped to 1.2
- `README.md` documents sync, theme, release tooling, CI and the new doctor checks
- Fish completions include `sync`, `theme` and `doctor --json`

### Fixed
- Restored `changelog` content and aligned version references to 1.2

==================================
Version  1.1
==================================

### Added
- Umbriel support alongside Hyprland, sharing one `cn45` engine
- UWSM Umbriel environment (`~/.config/uwsm/env-umbriel`)
- `cn45 layout [status|cycle|<layout>]` for both Hyprland and Umbriel
- Native layouts: Hyprland (`dwindle`, `master`, `scrolling`, `monocle`), Umbriel (`scrolling`, `dwindle`, `master`, `stacking`)
- Noctalia toast on every layout change
- JSON notification payloads in `cn45-notify` (fallback to `notify-send`)
- Full layout key layer (`Super+Alt`): cycle/set layout, focus, move/swap, tabs/groups, resize, center, maximize
- 135 native Umbriel keybinds (session, apps, workspaces, scratchpad, layouts, media, screenshots)
- Noctalia color sync for Hyprland and Umbriel, plus alacritty, btop, foot, GTK 3/4, kvantum, kitty, qt5ct/qt6ct
- Expanded `cn45 doctor` checks (Umbriel config, templates, theme overrides, qt colors, layout files)
- Rewritten `README.md`

### Changed
- Version bumped to 1.1
- Hyprland now uses native layouts via `cn.layout` (replaces `lua:fusion`)
- Umbriel layout keybinds now call `cn45 layout ...`
- Layout notifications go through Noctalia, not the compositor
- qt5ct/qt6ct and Kvantum paths are portable (`~` and relative links)
- CLI usage, fish completion, and `cn45 version` updated
- Renamed `bash_profile` to `.bash_profile`

### Fixed
- Theme config now comes only from `theme.toml` and the built-in `umbriel` template
- Umbriel template conflict and colors not applying
- Layout apply and status for Hyprland and Umbriel
- Notification payload (`timeout_ms`, icon)
- Arrow-key keybind conflicts
- `cn45 install|update|remove|boreup` dispatch
- Shell integration (`.bash_profile`, `.bashrc`, fish)
- GTK and nwg-look coexistence
- Config and syntax validation

==================================
Version 1
==================================

##  V1 First Realease

CN45 Dotfiles for UWSM + Hyprland + Noctalia.

### Features
- Installer with `--dry-run` (preview) and `--restore` (revert configs)
- Screenshot: area, annotate, window, active monitor, all monitors
- Color picker, night light, clipboard history
- Wallpaper gallery, random, previous, next
- Volume and brightness control (media keys or Super shortcuts)
- Launcher and control center
- Dynamic theming from Noctalia (colors or wallpaper)
- Kvantum theme for Qt, rebuild with `cn45 kvantum`
- GTK 2/3/4 theme (Tokyonight-Dark), managed with `nwg-look`
- kitty & alacritty with transparency + blur
- fish with Starship prompt, fastfetch on open, abbreviations `in`, `up`, `rm!`, `ff`
- `cn45` command: `install`, `update`, `remove`, `boreup`, `doctor`, `kvantum`
- Shell files included: `.bashrc`, `.bash_profile`, `.profile`, `.zshrc`, `.gtkrc-2.0` (old ones backed up)

### Notes
- After login, run: `noctalia msg templates-apply && cn45 doctor`
- Noctalia GUI settings (`settings.toml`) override the `.toml` files here
- HDMI brightness needs DDC/CI enabled in the monitor menu
- `aurmc` needs `aur-malware-check` (not included)
- `Super+O` panel needs the `suparman45/cn45-security` plugin
