# CN45 fish
if test -r /usr/share/cachyos-fish-config/cachyos-config.fish
    source /usr/share/cachyos-fish-config/cachyos-config.fish
end

fish_add_path -g $HOME/.local/bin

if status is-interactive
    function fish_greeting
        # in Alacritty: do not show
        if set -q ALACRITTY_WINDOW_ID; or test "$TERM" = alacritty
            return
        end

        sleep 0.1  # wait for the terminal window size to settle

        if test $COLUMNS -lt 45; or test $LINES -lt 15
            # too small: show nothing
            return
        else if test $COLUMNS -lt 70
            # narrow: no logo, compact info
            fastfetch --logo none --structure title:os:kernel:uptime:memory
        else if test $COLUMNS -lt 100; or test $LINES -lt 25
            # medium: small logo
            fastfetch --logo small --structure title:os:kernel:wm:shell:terminal:memory
        else
            # large: full display
            fastfetch
        end
    end

    # prompt: Starship (~/.config/starship.toml)
    command -q starship; and starship init fish | source

    if command -q eza
        alias ls 'eza --icons --group-directories-first'
        alias ll 'eza -lh --icons --git --group-directories-first'
        alias la 'eza -lah --icons --git --group-directories-first'
    end

    abbr -a in  'cn45 shell install'
    abbr -a up  'cn45 shell update'
    abbr -a rm! 'cn45 shell remove'
    abbr -a ff  fastfetch
    command -q neofetch; or alias neofetch fastfetch
end
