#!/bin/sh
# irctest.sh [IRSSI]: Irssi (brim_irssi) against a small IRC server on
# the loopback (ircd.pl), in the xterm of brimbelle (UTF-8, xterm -u8:
# IRIX has no UTF-8 locale) on $DISPLAY:
# - plain IRC: registration, the JOIN of #brim by the Perl script
#   (brimtest.pl, in scripts/autorun), the echo of a message in UTF-8 by
#   the script, a private message with the versions, QUIT; the log of
#   the channel (autolog); a shot of the window during the session;
# - TLS (LibreSSL): two connections to openssl s_server with a
#   self-signed certificate for localhost, verified (-tls_verify) with
#   it as the CA: to 127.0.0.1 (the name does not match: Irssi must
#   refuse it, and send nothing), and to localhost (it must register).
# Runs in build/irssi/test, with a home of its own.
# IRSSI: the program (default: the staged one).
# No set -e: the sh of IRIX would quit on the first check that fails
# inside backquotes; each failure is counted (fail).
D=${BRIM:-$HOME/brimbelle}
K=$D/pkg/brim_irssi
I=${1:-$D/stage/brim_irssi/usr/brimbelle/bin/irssi}
T=$D/build/irssi/test
B=/usr/brimbelle
XT=$B/bin/xterm
if [ -z "$DISPLAY" ]; then echo "irctest.sh: no DISPLAY"; exit 1; fi
rm -rf $T
mkdir -p $T/home/.irssi/scripts/autorun $T/tls/.irssi/scripts/autorun
cd $T || exit 1
HOME=$T/home
export HOME
# the Perl modules of Irssi (Irssi.pm and its XS modules) next to the
# irssi tested: those of the stage before the package is installed
PERL5LIB=`dirname $I`/../lib/perl5/site_perl/5.44.0/irix-n32-64int
export PERL5LIB
fail=0
port=`expr 20000 + $$ % 5000`
tport=`expr $port + 1`

# wait SECONDS COMMAND...: until COMMAND succeeds, at most SECONDS
wait_for() {
	n=$1; shift
	while [ $n -gt 0 ]; do
		if "$@" > /dev/null 2>&1; then return 0; fi
		sleep 1; n=`expr $n - 1`
	done
	return 1
}
# has FILE TEXT: a line of FILE has TEXT (bytes, no pattern)
has() {
	perl -e 'my ($f, $t) = @ARGV; open my $h, "<", $f or exit 1; binmode $h;
		while (<$h>) { exit 0 if index($_, $t) >= 0 } exit 1' "$1" "$2"
}
check() {
	if has "$2" "$3"; then echo "$1: ok"; else echo "$1: FAILED"; fail=1; fi
}
# xterm TITLE HOME: Irssi in an xterm, with the arguments after HOME
# (-u8 +lc: UTF-8; -u8 alone is undone in the C locale of IRIX, which has
# no UTF-8 locale: the "locale" resource, "medium", turns UTF-8 off)
xt() {
	title=$1; home=$2; shift 2
	$XT -u8 +lc -title $title -geometry 100x26+60+60 -fa "DejaVu Sans Mono" -fs 9 \
		-e $I --home=$home "$@" > $T/$title.xterm.log 2>&1 &
	xpid=$!
}
# end PID SECONDS: wait for PID to end, else kill it, and its children
# first (Irssi outlives the xterm it runs in)
end() {
	if wait_for $2 sh -c "kill -0 $1 || exit 0; exit 1"; then :; else
		echo "pid $1 still there after $2 s: killed"
		for q in `ps -e -o pid,ppid | awk -v p=$1 '$2 == p { print $1 }'`; do
			kill $q 2>/dev/null
		done
		sleep 1; kill $1 2>/dev/null; sleep 2
		kill -9 $1 2>/dev/null; fail=1
	fi
}
# shot TITLE FILE: the window named TITLE, in FILE (PNG)
shot() {
	g=`/usr/bin/X11/xwininfo -name $1 | perl -ne '
		$x = $1 if /Absolute upper-left X:\s+(-?\d+)/; $y = $1 if /Absolute upper-left Y:\s+(-?\d+)/;
		$w = $1 if /Width:\s+(\d+)/; $h = $1 if /Height:\s+(\d+)/;
		END { print "$w $h $x $y\n" if $w }'`
	if [ -n "$g" ]; then
		set -- $g $2
		sh=`/usr/bin/X11/xwininfo -root | perl -ne 'print $1 if /Height: (\d+)/'`
		/usr/sbin/scrsave $T/shot.rgb $3 `expr $3 + $1 - 1` `expr $sh - $4 - $2` `expr $sh - $4 - 1` > /dev/null 2>&1
		/usr/sbin/imgcopy -fPNG $T/shot.rgb $5 > /dev/null 2>&1
		rm -f $T/shot.rgb
		echo "window: $1 x $2 at $3,$4 (`basename $5`)"
	else
		echo "window: not found"; fail=1
	fi
}

# plain IRC
cp $K/brimtest.pl $T/home/.irssi/scripts/autorun/
printf '/set term_charset UTF-8\n/set autolog on\n' > $T/home/.irssi/startup
perl $K/ircd.pl $port $T/irc.log 15 > $T/ircd.out 2>&1 &
spid=$!
sleep 2
xt brim-irssi-test $T/home/.irssi -c 127.0.0.1 -p $port -n brimtest
if wait_for 90 has $T/irc.log 'PRIVMSG #brim :echo: '; then
	sleep 3
	shot brim-irssi-test $T/shot.png
else
	echo "plain: no echo from the Perl script after 90 s"; fail=1
	shot brim-irssi-test $T/shot.png
fi
end $xpid 60
end $spid 10
check "plain: registration (NICK)" $T/irc.log '< NICK brimtest'
check "plain: registration (USER)" $T/irc.log '< USER '
check "plain: JOIN by the Perl script" $T/irc.log '< JOIN #brim'
check "plain: echo in UTF-8 by the Perl script" $T/irc.log "< PRIVMSG #brim :echo: h`printf '\303\251'`llo w`printf '\303\266'`rld `printf '\342\202\254'`"
check "plain: private message" $T/irc.log '< PRIVMSG tester :bye from Irssi '
check "plain: QUIT" $T/irc.log '< QUIT :done'
egrep '^< PRIVMSG tester' $T/irc.log | sed 's/^< /plain: /'
l=`find $T/home -name '*brim*.log' -print | sed 1q`
if [ -n "$l" ]; then
	check "plain: the log of #brim (`basename $l`)" $l "!echo h`printf '\303\251'`llo w`printf '\303\266'`rld `printf '\342\202\254'`"
else
	echo "plain: no log of #brim"; fail=1
fi

# TLS
cd $T/tls || exit 1
/usr/brimbelle/bin/openssl ecparam -name prime256v1 -genkey -noout -out k.pem
/usr/brimbelle/bin/openssl req -x509 -new -key k.pem -out c.pem -days 2 -subj /CN=localhost
(sleep 60) | /usr/brimbelle/bin/openssl s_server -accept $tport -cert c.pem -key k.pem \
	-quiet -naccept 2 > $T/tls.out 2> $T/tls.err &
tpid=$!
# one connection after the other (s_server serves one at a time): to
# 127.0.0.1 as brimbad, 8 s later to localhost as brimtls, quit at 35 s
cat > $T/tls/.irssi/scripts/autorun/tls.pl <<'EOP'
use strict;
use Irssi;
# -nocap: s_server never answers the CAP LS, and Irssi would wait for it
# before NICK
my $opt = "-nocap -tls -tls_verify -tls_cafile $ENV{BRIM_TLS_CA}";
Irssi::command("set nick brimbad");
Irssi::command("connect $opt 127.0.0.1 $ENV{BRIM_TLS_PORT}");
Irssi::timeout_add_once(8000, sub {
	Irssi::command("set nick brimtls");
	Irssi::command("connect -4 $opt localhost $ENV{BRIM_TLS_PORT}");
}, undef);
Irssi::timeout_add_once(35000, sub { Irssi::command('quit') }, undef);
EOP
printf '/set term_charset UTF-8\n' > $T/tls/.irssi/startup
sleep 2
HOME=$T/tls
BRIM_TLS_CA=$T/tls/c.pem
BRIM_TLS_PORT=$tport
export BRIM_TLS_CA BRIM_TLS_PORT
xt brim-irssi-tls $T/tls/.irssi
# the window after the two connections (the refusal of 127.0.0.1 and
# the registration with localhost are written there)
sleep 25
shot brim-irssi-tls $T/shot-tls.png
end $xpid 90
kill $tpid 2>/dev/null
if [ -s $T/tls.err ]; then sort -u $T/tls.err | sed 5q | sed "s/^/tls: s_server: /"; fi
check "tls: registration with localhost, certificate verified" $T/tls.out 'NICK brimtls'
if has $T/tls.out 'NICK brimbad'; then
	echo "tls: 127.0.0.1 accepted with a certificate for localhost: FAILED"; fail=1
else
	echo "tls: 127.0.0.1 refused (the certificate is for localhost): ok"
fi

cd $T
for f in core home/core tls/core; do
	if [ -f $f ]; then echo "core: $f"; fail=1; fi
done
if [ -s $T/brim-irssi-test.xterm.log ] || [ -s $T/brim-irssi-tls.xterm.log ]; then
	echo "messages:"; cat $T/*.xterm.log | sort | uniq -c | sed 10q
fi
if [ $fail = 0 ]; then echo "irctest.sh: all passed"; else echo "irctest.sh: FAILED"; exit 1; fi
