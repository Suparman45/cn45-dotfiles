# CN45 Dotfiles (UWSM + Hyprland + Noctalia)

```bash
git clone https://github.com/Suparman45/cn45_dotfiles.git
cd cn45_dotfiles
chmod +x ./install.sh
./install.sh
```
## Notes
- ./install.sh --dry-run, preview the plan
- ./install.sh, install
- ./install.sh --restore, revert configuration files (packages & services are not removed)

After logging in: 
```bash 
noctalia msg templates-apply && cn45 doctor
```

## Keybindings
| Key | Action |
|---|---|
| Print / Alt+Print | area screenshot |
| Shift+Print | area + annotate |
| Super+Print | window |
| Ctrl+Print / Ctrl+Shift+Print | active monitor / all monitors |
| Super+Shift+C | color picker |
| Super+Ctrl+G / C / Left / Right | wallpaper gallery / random / previous / next |
| Media keys, or Super + = / - | volume |
| Brightness keys, or Super+Shift + = / - | brightness |
| Super+Shift+N | night light |
| Super+V | clipboard |
| Super+D / Super+C | launcher / control center |

## Theming
Change colors in Noctalia Settings, or set `source = "wallpaper"` in `~/.config/noctalia/theme.toml`.
Kvantum takes its widget shapes from KvArcDark/KvArc and only its palette colors from Noctalia,
so some parts do not match exactly. For accurate Qt colors, set `CN45_QT_STYLE=Fusion`
in `~/.config/uwsm/env` and change `style=` in `qt6ct.conf`.

## Kvantum
Everything lives in `~/.local/share/cn45/kvantum/`; `~/.config/Kvantum/Noctalia` is only a link.
Rebuild it with `cn45 kvantum`.

## Shell files
`.bash_profile`, `.bashrc`, `.profile`, `.zshrc` and `.gtkrc-2.0` are installed too (old ones are backed up).
- `.bashrc`: non-interactive shells are no longer redirected to fish.
- `.bash_profile`: now loads `.profile`, so uwsm autostart works.
- GTK 2/3/4 use Tokyonight-Dark, which you can change with nwg-look.

## Terminal
- kitty & alacritty: transparency + blur, colors follow Noctalia.
- fish: Starship prompt, neofetch-style summary (fastfetch) when the terminal opens, abbreviations `in`, `up`, `rm!`, `ff`.
- `cn45 shell install|update|remove|boreup` (boreup is for the BORE kernel only).

## GTK 3/4 (nwg-look)
Theme, icons, cursor and fonts are managed with `nwg-look`; Noctalia no longer overrides them.
Want GTK colors to follow Noctalia? Add `"gtk3", "gtk4"` to `builtin_ids` in `theme.toml`.

## More notes
- Settings made in the Noctalia GUI (`settings.toml`) override the `.toml` files here.
- HDMI monitor brightness requires DDC/CI to be enabled in the monitor menu, then log in again.
- `aurmc` calls `aur-malware-check`, which is not included.
- The `Super+O` panel requires the `suparman45/cn45-security` plugin.
