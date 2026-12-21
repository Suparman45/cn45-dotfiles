complete -c cn45 -f
complete -c cn45 -n __fish_use_subcommand -a 'run ctrl look layout sync theme kvantum install update remove boreup noct doctor version help'
complete -c cn45 -n '__fish_seen_subcommand_from noct' -a 'completions config dmenu firefox-theme plugins theme msg'
complete -c cn45 -n '__fish_seen_subcommand_from ctrl' -a '--refresh --fullscreen --gamemode --optimize --clip --cmd --night --bars --upd --brightness --volume --power --version'
complete -c cn45 -n '__fish_seen_subcommand_from layout' -a 'status cycle dwindle master scrolling monocle stacking'
complete -c cn45 -n '__fish_seen_subcommand_from sync' -a 'status --to-live --from-live --link --dry-run --include-generated --yes --repo'
complete -c cn45 -n '__fish_seen_subcommand_from theme' -a 'status export reset apply set --dry-run --yes --repo --live --apply'
complete -c cn45 -n '__fish_seen_subcommand_from doctor' -a '--json --help'
