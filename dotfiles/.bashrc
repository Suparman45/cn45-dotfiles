#
# ~/.bashrc
#

# If not running interactively, don't do anything
[[ $- != *i* ]] && return

alias ls='ls --color=auto'
alias grep='grep --color=auto'
PS1='[\u@\h \W]\$ '
alias sandbox="$HOME/.local/bin/sandbox"

# Auto-launch Fish, unless bash was started from within fish
if [[ -x /usr/bin/fish && -z "${BASH_EXECUTION_STRING:-}" && "$(ps -o comm= -p "$PPID")" != fish ]]; then
    exec fish
fi
