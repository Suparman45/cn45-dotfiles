#
# ~/.profile
#

# Security Settings
umask 077
export HISTCONTROL=ignoreboth:erasedups

# UWSM Check
if command -v uwsm >/dev/null 2>&1 && uwsm check may-start && uwsm select; then
	exec uwsm start default
fi
