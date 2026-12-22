# CN45 Dotfiles

Arch Linux based dotfiles with UWSM + Hyprland/Umbriel + Noctalia

## Install

```bash
git clone https://github.com/Suparman45/cn45_dotfiles.git
cd cn45_dotfiles
chmod +x ./install.sh
./install.sh
```

`./install.sh` installs packages from `packages/*.txt`, deploys `dotfiles/` to `$HOME` with backups, enables the session services and builds the Kvantum theme.

| Option | Description |
|---|---|
| `--dry-run` | Preview the installation plan without changing anything |
| `--no-packages` | Deploy configuration only |
| `--no-apps` | Skip optional applications (`apps.txt`) |
| `--no-chaotic` | Do not add the Chaotic-AUR repository |
| `--helper=paru\|yay` | AUR helper to install (default `paru`) |
| `--no-services` | Do not enable systemd services or `i2c-dev` |
| `--yes`, `-y` | Skip confirmation prompts |
| `--restore` | Restore files from the latest backup (packages/services are not removed) |

Backups are stored in `~/.local/state/cn45/backups/`. Existing machine-specific files (`.config/hypr/monitors.lua`, `.config/hypr/workspaces.lua`, `.config/hypr/noctalia.lua`, `.config/noctalia/.face`) and nwg-look GTK choices are kept.

After logging out, choose **Hyprland (uwsm-managed)** or **Umbriel (uwsm-managed)** in the display manager, then run:

```bash
noctalia msg templates-apply
cn45 doctor
cn45 version
```

## What's new in 1.2

- **`cn45 sync`** to compare and synchronize the dotfiles repo with live `$HOME`, with `sync.manifest` exclusions, backups, `--dry-run`, `--to-live`, `--from-live` and `--link`.
- **`cn45 theme`** to inspect declarative vs live theme state, snapshot live generated files to the repo, remove live `[theme]` overrides and edit `theme.toml` keys with validation.
- **`cn45 doctor --json`** plus version consistency checks across `VERSION`, `M.version`, repo and README.
- **Release and CI tooling**: `scripts/release.sh`, `scripts/check.sh`, isolated smoke tests in `tests/smoke.sh` and GitHub Actions CI.
- **Installer/engine integration**: `install.sh` records the repo root for `cn45 sync` / `cn45 theme`; fish completions updated.
- All 1.1 highlights remain: Hyprland + Umbriel sessions, native layout switching with Noctalia toasts, layout key layer, Noctalia color sync and `cn45 doctor`.

## Project structure

| Path | Purpose |
|---|---|
| `install.sh` | Installer, backup/restore and package setup |
| `dotfiles/` | Files deployed to `$HOME` (`.config/`, `.local/`, shell rc files) |
| `dotfiles/.local/bin/cn45` | Main CLI dispatcher |
| `dotfiles/.local/share/cn45/` | Shared engine: bash libraries, Hyprland Lua modules, Umbriel includes, Kvantum assets, `sync.manifest`, `VERSION` |
| `dotfiles/.config/umbriel/config.toml` | Umbriel entrypoint and include list |
| `dotfiles/.config/noctalia/` | Declarative config (including the `cn45-plugins` plugin source), theme, palettes and custom Hyprland color template |
| `dotfiles/.config/uwsm/` | UWSM environment files for Hyprland and Umbriel |
| `scripts/release.sh` | Release helper: bump versions, update changelog, commit and tag |
| `scripts/check.sh`, `tests/smoke.sh` | Local/CI checks and isolated smoke tests |
| `.github/workflows/ci.yml` | GitHub Actions CI for syntax checks and smoke tests |
| `packages/core.txt`, `theme.txt`, `apps.txt` | Package lists |
| `changelog.md` | Release notes |

## Sessions and UWSM

- **Hyprland**: `~/.config/hypr/hyprland.lua` loads `~/.local/share/cn45/hypr/land.lua`, which loads machine modules (`monitors.lua`, `workspaces.lua`) and the engine `loader.lua`. The loader applies `env`, `settings`, `style`, `animations`, `winrules`, `gamemode` and `keybinds`. Personal overrides go in `~/.config/cn45/hypr.d/*.lua`.
- **Umbriel**: `~/.config/umbriel/config.toml` includes the engine files under `~/.local/share/cn45/umbriel/` (`settings.toml`, `env.toml`, `style.toml`, `winrules.toml`, `keybinds.toml`), followed by optional personal overrides in `~/.config/cn45/umbriel.toml` and generated `noctalia.toml` last.
- **UWSM environment**: `~/.config/uwsm/env-hyprland` and `~/.config/uwsm/env-umbriel` provide the session environment before the compositor starts. `env-umbriel` mirrors the variables from `umbriel/env.toml` (Hyprland/Aquamarine-specific variables excluded) so systemd user services start with the same environment. `uwsm/env.d/*.sh` is loaded automatically.
- Both sessions start the same bootstrap via `cn45 run start autorun` (environment, GTK, cursor, Fcitx5 and Noctalia).

## `cn45` engine

`cn45` is the single entry point in `~/.local/bin/cn45`:

| Command | Description |
|---|---|
| `cn45 run start <module>` | Bootstrap or launch: `autorun`, `term`, `browser`, `editor`, `fileman`, `mail`, `launcher`, `secure`; also `cn45 run -e <file>` and app launcher args |
| `cn45 ctrl --<flag> [target]` | Refresh session, fullscreen/bars, gamemode, optimize, clipboard, control center, night light, updates, brightness, volume, power/profile controls |
| `cn45 look -w <target>` | Wallpaper: `random`, `next`, `prev`, `get`, `set <img>`, `gallery` |
| `cn45 look -s <target>` | Screenshot: `area`, `edit`, `window`, `full`, `all`, `draw`; `color` for color picker |
| `cn45 layout [status\|cycle\|<layout>]` | Query or switch the active compositor's native layout and show the Noctalia toast |
| `cn45 sync [status\|--to-live\|--from-live\|--link]` | Compare or synchronize the dotfiles repo with live `$HOME` (excludes generated/keep/nwg files; `--dry-run` supported) |
| `cn45 theme [status\|export\|reset\|apply\|set]` | Inspect declarative vs live theme state, snapshot live generated files to the repo, remove `[theme]` overrides or edit `theme.toml` keys |
| `cn45 kvantum` | Rebuild the Kvantum theme from the current Noctalia palette |
| `cn45 install\|-i <pkg...>` | Install packages with `paru`/`yay`/`pacman` |
| `cn45 update\|-U` | Update system packages |
| `cn45 remove\|-r <pkg...>` | Remove packages and unused dependencies |
| `cn45 boreup [0\|1]` | Set `kernel.sched_bore` (BORE kernel only; default `1`) |
| `cn45 noct <...>` | Noctalia CLI/helper bridge (`completions`, `config`, `dmenu`, `firefox-theme`, `msg`, `plugins`, `theme`) |
| `cn45 doctor [--json]` | Check dependencies, session, version consistency, theme/template state and live compositor health |
| `cn45 version` | Print the installed version (`cn45 1.2`) |

### Sync, theme and release tooling

These helpers keep the repo and live environment consistent without touching the active palette by accident.

- **`cn45 sync`** compares `dotfiles/` with `$HOME`. The repo root is resolved from `--repo DIR`, `CN45_REPO`, `~/.local/state/cn45/repo-root` (written by `install.sh`) or the current directory.
  - `status` (default) lists managed drift and a separate generated-output summary.
  - `--to-live` copies managed files repo → live with backups in `~/.local/state/cn45/backups/sync_*`; `--from-live` copies live → repo; `--link` replaces live managed files with symlinks to the repo.
  - `sync.manifest` marks Noctalia template outputs as `generated` (excluded unless `--include-generated`), machine-specific files as `keep`, and nwg-look GTK files as `nwg`; `keep`/`nwg` are always skipped.
  - `--dry-run` shows the plan; non-interactive runs require `--yes`.
- **`cn45 theme`**:
  - `status` shows `theme.toml`, any `[theme]` override in live `settings.toml`, live Noctalia values and generated snapshot drift.
  - `export [--dry-run] [--yes]` copies live `theme.toml` and generated theme outputs into the repo snapshot.
  - `reset [--dry-run] [--yes] [--apply]` removes `[theme*]` sections from live `settings.toml` (with a backup); `--apply` runs `noctalia msg templates-apply`.
  - `apply` runs `noctalia msg templates-apply`; `set <key> <value>` updates a `[theme]` key in the repo copy (`--live` edits the live file, `--dry-run` previews).
- **Release and checks**:
  - `bash scripts/check.sh` runs bash/Lua/fish syntax checks, shellcheck (errors), manifest validation and isolated smoke tests; CI runs the same on push/PR.
  - `scripts/release.sh <version> [--dry-run] [--allow-dirty] [--no-commit] [--no-tag] [--push]` updates `VERSION`, `M.version`, README version references and `changelog.md` (prepending a new entry), then commits and creates an annotated `v<version>` tag.

## Native layouts and Noctalia notifications

Only layouts native to each compositor are supported. Niri, Scroll, i3 and the old custom `lua:fusion` layout module are not used.

| Compositor | Native layouts | Cycle order | How it applies | Tuning file |
|---|---|---|---|---|
| Hyprland | `dwindle`, `master`, `scrolling`, `monocle` | `dwindle → master → scrolling → monocle` | `hl.config({ ["general.layout"] = ... })` (in-process) or `hyprctl eval` from CLI | `~/.local/share/cn45/hypr/configs/settings.lua` |
| Umbriel | `scrolling`, `dwindle`, `master`, `stacking` | `dwindle → master → scrolling → stacking` | `umbriel msg workspace-set-layout <mode>` on the active workspace | `~/.local/share/cn45/umbriel/settings.toml` |

- `cn45 layout status` reads the current layout (`hyprctl activeworkspace -j` / `umbriel workspaces` focused workspace).
- `cn45 layout <layout>` validates the mode against the active compositor; unsupported modes are rejected with exit code `1` (for example `monocle` on Umbriel).
- Every layout change shows a **Noctalia** toast through `cn45-notify`: title `Layout: <Label>`, short description, Tabler icon, `1800 ms` timeout and `low` urgency. No compositor-native notification is used.
- `cn45-notify <title> [body] [timeout_ms] [icon] [urgency]` sends a JSON payload (`app_name`, `summary`, `body`, `urgency`, `timeout_ms`, `icon`) via `jq` to `noctalia msg notification-show`, then falls back to positional `notification-show`, then `notify-send`.
- Hyprland's `cn.layout.set()` calls `cn45 layout notify <layout>`. Umbriel layout keybinds spawn `cn45 layout ...` so layout change and toast happen together.
- Icons: `layout-grid` (dwindle), `layout-sidebar-right` (master), `layout-columns` (scrolling), `window-maximize` (monocle), `stack-2` (stacking).

### Layout keybindings (`Super+Alt` layer)

| Action | Keys |
|---|---|
| Cycle layout | `Super+Alt+Space` |
| Dwindle / Master / Scrolling | `Super+Alt+D` / `Super+Alt+M` / `Super+Alt+S` |
| Monocle (Hyprland only) | `Super+Alt+O` |
| Stacking (Umbriel only) | `Super+Alt+B` |
| Focus left / right / up / down | `Super+Alt+H/L/K/J` or `Super+Alt+←/→/↑/↓` |
| Move/swap column left / right | `Super+Alt+Shift+H/L` or `Super+Alt+Shift+←/→` |
| Move window up / down | `Super+Alt+Shift+K/J` or `Super+Alt+Shift+↑/↓` |
| Toggle tab/group | `Super+Alt+W` |
| Previous / next tab | `Super+Alt+Ctrl+←` / `Super+Alt+Ctrl+→` |
| Move tab backward / forward | `Super+Alt+Ctrl+Shift+←` / `Super+Alt+Ctrl+Shift+→` |
| Cycle window next / previous | `Super+Alt+Tab` / `Super+Alt+Shift+Tab` |
| Scrolling consume/expel, center, resize | `Super+Alt+Comma` / `Period`, `C`, `R` / `Shift+R`, `Equal` / `Minus` |
| Scroll strip | `Super+Alt+Page_Up` / `Page_Down` |
| Dwindle toggle split | `Super+Alt+T` |
| Master count decrease / increase | `Super+Alt+[` / `Super+Alt+]` |
| Maximize window | `Super+Alt+F` |

Hyprland also has workspace layout rules in `workspaces.lua`; Umbriel supports per-workspace `[workspace.layout]` overrides in `~/.config/cn45/umbriel.toml`. See the keybind files for every layout-specific binding (`hypr/configs/keybinds.lua` and `umbriel/keybinds.toml`).

## Keybindings

### Session, apps and windows

| Key | Action |
|---|---|
| `Super+Return` / `Super+B` / `Super+K` / `Super+E` | Terminal / browser / editor / file manager |
| `Alt+Ctrl+M` / `Alt+Ctrl+Return` | Mail / Alacritty |
| `Super+D` / `Super+C` / `Super+V` | Launcher / control center / clipboard |
| `Super+Q` / `Alt+Ctrl+Space` | Close window / toggle floating |
| `Super+F` / `Super+M` | Fullscreen (auto-hide bars) / maximize |
| `Super+Shift+R` | Refresh shell and reload compositor without closing windows |
| `Super+Shift+G` | Toggle gamemode |
| `Super+Shift+P` | Cycle power profile |
| `Super+Shift+O` | System optimize |
| `Super+O` | Security panel (`suparman45/cn45-security` plugin) |
| `Super+Shift+L` / `Super+Shift+S` | Lock / freeze (hibernate) |
| `Super+Shift+Q` / `Super+End` | Log out / power menu |
| `Super+Arrow` | Focus window in direction |
| `Alt+Ctrl+Arrow` | Move window in direction |

### Workspaces, scratchpad and mouse

| Key | Action |
|---|---|
| `Super+1…0` | Switch to workspace 1–10 |
| `Alt+Shift+1…0` | Move window to workspace 1–10 |
| `Alt+Ctrl+1…0` | Move window silently to workspace 1–10 |
| `Super+scroll` | Previous / next workspace |
| `Alt+Ctrl+S` | Toggle special workspace (Hyprland) / scratchpad (Umbriel) |
| `Super+Shift+Space` / `Super+Ctrl+Space` / `Super+Tab` | Umbriel scratchpad: move to / restore from / focus next |

### Screenshots, wallpaper and media

| Key | Action |
|---|---|
| `Print` / `Alt+Print` | Area screenshot |
| `Shift+Print` | Area screenshot + annotate |
| `Super+Print` | Window screenshot |
| `Ctrl+Print` / `Ctrl+Shift+Print` | Active monitor / all monitors |
| `Super+Shift+C` | Color picker |
| `Super+Ctrl+G` / `Super+Ctrl+C` | Wallpaper gallery / random |
| `Super+Ctrl+←` / `Super+Ctrl+→` | Previous / next wallpaper |
| Media keys, or `Super+=` / `Super+-` | Volume |
| Brightness keys, or `Super+Shift+=` / `Super+Shift+-` | Brightness |
| `Super+Shift+N` | Night light |

## Theming

Noctalia is the single source of colors for the desktop, terminals, Qt/Kvantum and Umbriel.

- `~/.config/noctalia/theme.toml` is the declarative theme: `mode = "dark"`, `shell_mode = "dark"`, wallpaper-derived colors (`source = "wallpaper"`, `wallpaper_scheme = "soft"`, `custom_palette = "soft-candy"`), `pure_black_dark = true`.
- Built-in templates enabled: `alacritty`, `btop`, `foot`, `gtk3`, `gtk4`, `hyprland`, `kcolorscheme`, `kitty`, `luciole`, `qt`, `umbriel`.
- Custom templates: `hyprland_lua` generates `~/.config/hypr/noctalia-colors.lua` (and reloads Hyprland only when it is running, so it is safe under Umbriel); `kvantum` generates `~/.local/share/cn45/kvantum/colors.ini` and rebuilds the Kvantum theme.
- **Umbriel template**: the built-in `umbriel` template writes `~/.config/umbriel/noctalia.toml` and keeps `"noctalia.toml"` as the last entry in `[include.optional].files` of `~/.config/umbriel/config.toml`. Do not add a user `umbriel` template; `cn45 doctor` checks for this and for unrendered placeholders.
- Changes made in the Noctalia GUI (`~/.local/state/noctalia/settings.toml`) override `theme.toml`. Keep `[theme]` and `[theme.templates].builtin_ids` out of `settings.toml` so the declarative theme stays authoritative; `cn45 doctor` warns about such overrides.
- Apply theme changes with `noctalia msg templates-apply` (the Kvantum post-hook runs automatically) or rebuild manually with `cn45 kvantum`.

### Kvantum and Qt

Kvantum assets live in `~/.local/share/cn45/kvantum/`; `~/.config/Kvantum/Noctalia` is a relative symlink to `../../.local/share/cn45/kvantum/Noctalia`. Widget shapes come from KvArcDark/KvArc and only the palette colors come from Noctalia, so some details may not match exactly. For exact Qt colors, set `CN45_QT_STYLE=Fusion` in the UWSM environment (`~/.config/uwsm/env-hyprland` / `env-umbriel` or `uwsm/env.d`) and change `style=` in `qt6ct.conf`/`qt5ct.conf`.

qt5ct/qt6ct color scheme paths use `~` (not `@HOME@`) for portability.

### GTK 3/4 (nwg-look)

Theme, icons, cursor and fonts are managed with `nwg-look` (GTK 2/3/4 use `Tokyonight-Dark`, `Sweet-Rainbow`, `catppuccin-mocha-red-cursors`, `Adwaita Sans 11`). The Noctalia `gtk3`/`gtk4` templates generate `noctalia.css` / `noctalia-extensions.css`, imported from `gtk.css`, so widget accent colors follow Noctalia while the GTK theme chrome stays under nwg-look's control.

## Terminal and shell files

- `kitty`, `alacritty` and `foot`: transparency/blur and colors follow Noctalia; `btop` uses the generated `noctalia.theme`.
- `fish`: Starship prompt, adaptive `fastfetch` greeting, `eza` aliases (`ls`, `ll`, `la`), abbreviations `in`, `up`, `rm!`, `ff`, and `cn45` completion including layout modes.
- `.bash_profile` (loads `.profile` so UWSM autostart works), `.bashrc` (non-interactive shells are not redirected to fish), `.profile`, `.zshrc` and `.gtkrc-2.0` are installed with backups.

## More notes

- `cn45 doctor` validates dependencies, compositor session, version consistency, Noctalia/Umbriel config, template state and live config errors. Optional missing packages and a deliberate `settings.toml` theme override appear as warnings. Use `--json` for machine-readable output.
- HDMI monitor brightness requires DDC/CI enabled in the monitor menu; the installer adds `i2c-dev` and the user to the `i2c` group, then log in again.
- `aurmc` calls `aur-malware-check`, which is not included.
- `~/.config/noctalia/config.toml` pre-seeds the `cn45-plugins` plugin source, so it appears in **Settings → Plugins** from the start; enable `suparman45/cn45-security` there to use the `Super+O` panel.
- Layout keys differ by compositor only for the extra mode: `Super+Alt+O` = monocle on Hyprland, `Super+Alt+B` = stacking on Umbriel.
