#!/bin/sh
# check.sh: test the tmux of stage/brim_tmux without a terminal: detached
# sessions driven with send-keys and read with capture-pane and formats.
# Output: build/tmux/check.log (also on stdout). Exit status: failures.
D=${BRIM:-$HOME/brimbelle}
S=$D/stage/brim_tmux/usr/brimbelle
W=$D/build/tmux
T=$S/bin/tmux
PATH=/usr/brimbelle/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
# the server socket goes in TMUX_TMPDIR, not in /tmp
TMUX_TMPDIR=$W/sock
export TMUX_TMPDIR
unset TMUX
LANG=C
export LANG
rm -rf $W/sock
mkdir -m 700 -p $W/sock

ok=0
ko=0
t() { $T -u -L check -f /dev/null "$@"; }
check() {
	if [ "$3" = "$2" ]; then
		echo "ok   $1"; ok=`expr $ok + 1`
	else
		echo "FAIL $1: wanted [$2], got [$3]"; ko=`expr $ko + 1`
	fi
}
# wait up to $2 tenths of a second for a pane line equal to $1
waitline() {
	n=0
	while [ $n -lt $2 ]; do
		t capture-pane -p -t c:0.0 | grep -x "$1" > /dev/null && return 0
		perl -e 'select(undef, undef, undef, 0.1)'
		n=`expr $n + 1`
	done
	return 1
}

(
check "version" "tmux 3.8" "`t -V`"

t new-session -d -s c -x 80 -y 24 /bin/sh
check "new-session, list-sessions" "c" "`t list-sessions -F '#{session_name}'`"

# poll() must wake up the server on pane output (/dev/poll did not on
# IRIX): the line must come back at once
t send-keys -t c:0.0 'echo REA''DY' Enter
if waitline READY 30; then r=yes; else r=no; fi
check "pane output within 3 s (poll)" yes $r

# UTF-8 in a pane, with LANG=C (IRIX has no UTF-8 locale) and -u
t send-keys -t c:0.0 "printf '\\303\\251t\\303\\251 \\344\\270\\255\\346\\226\\207 |\\n'" Enter
u=`printf '\303\251t\303\251 \344\270\255\346\226\207 |'`
if waitline "$u" 30; then r=yes; else r=no; fi
check "UTF-8 line in a pane (été 中文 |)" yes $r
t set -g @u "été 中文"
check "display width with utf8proc (#{w:} of été 中文)" 8 "`t display -p '#{w:@u}'`"
check "length in bytes (#{n:} of été 中文)" 12 "`t display -p '#{n:@u}'`"

# formats printed with %zu before the brimbelle patch
t set-buffer -b b1 hello
check "#{buffer_size}" "b1 5" "`t list-buffers -F '#{buffer_name} #{buffer_size}'`"
t set -g @v hello
check "#{n:} (printed with %zu)" 5 "`t display -p '#{n:@v}'`"
h=`t display -p -t c:0.0 '#{history_bytes}'`
case "$h" in [0-9]*) r=number ;; *) r="$h" ;; esac
check "#{history_bytes} is a number" number "$r"

# file descriptors passed from the client to the server (SCM_RIGHTS in
# the XPG5 struct msghdr of compat/imsg-buffer.c)
echo 'from stdin' | t load-buffer -b b2 -
check "load-buffer - (stdin passed to the server)" "from stdin" "`t show-buffer -b b2`"
check "save-buffer - (stdout passed to the server)" "from stdin" "`t save-buffer -b b2 -`"
check "run-shell" "RS" "`t run-shell 'echo RS'`"

t split-window -d -t c:0 /bin/sh
check "split-window" 2 "`t list-panes -t c:0 | wc -l | sed 's/ //g'`"
t new-window -d -t c:1 /bin/sh
check "new-window" "0 1" "`t list-windows -t c -F '#{window_index}' | tr '\n' ' ' | sed 's/ $//'`"

# osdep_get_name() reads /proc/pinfo for the pane's foreground program
t send-keys -t c:0.0 'sleep 30' Enter
sleep 2
check "#{pane_current_command} (/proc/pinfo)" sleep \
	"`t display -p -t c:0.0 '#{pane_current_command}'`"
t send-keys -t c:0.0 C-c

# 64-bit key codes
t bind-key -n M-F12 display-message x
check "64-bit key code (M-F12)" "M-F12" \
	"`t list-keys -T root M-F12 | sed 's/.*-T root *//; s/ .*//'`"

# control mode, without a terminal
c=`(echo 'display -p ctl'; sleep 1) | t -C attach -t c 2>&1 | grep -x ctl`
check "control mode (-C)" ctl "$c"

t kill-server
sleep 1
if t list-sessions > /dev/null 2>&1; then r=running; else r=gone; fi
check "kill-server" gone $r

echo "$ok ok, $ko failed"
exit $ko
) 2>&1 | tee $W/check.log
rm -rf $W/sock
grep ', 0 failed$' $W/check.log > /dev/null
