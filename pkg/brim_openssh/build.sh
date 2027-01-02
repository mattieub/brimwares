#!/bin/sh
# build.sh: build OpenSSH 10.7p2 for brim_openssh with brim_gcc 4.7.4,
# brim_bash and brim_gmake, against brim_libressl and brim_zlib, and
# install it in stage/brim_openssh.
# CHECK=1 also runs the test suite: file-tests, unit, then each t-exec
# test alone, under a watchdog (CHECK_LTESTS="connect ..." for some
# only). Results in build/openssh/check.sum, output in check.log.
set -e
V=10.7p2
# the 10.7p2 archive unpacks as openssh-10.7p1: the same files under both
# names (release notes of 10.7: the portable release calls itself p2 by
# mistake)
SD=openssh-10.7p1
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_openssh
S=$D/stage/brim_openssh
B=/usr/brimbelle
W=$D/build/openssh
G=$B/gcc-4.7/bin/gcc
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/openssh-$V.tar.gz | tar xf -
cd $SD
# the IRIX printf knows no %zu (it writes without end): %lu and a cast
# where OpenSSH calls the libc printf/fprintf directly
patch -p1 -s < $K/openssh-$V-printf-zu.patch
# the IRIX getnameinfo() refuses "::" (EAI_NONAME, even numeric): sshd did
# not listen on IPv6. A wrapper in openbsd-compat/port-irix.c, used with
# -DIRIX_GETNAMEINFO_HACK (as AIX_GETNAMEINFO_HACK)
patch -p1 -s < $K/openssh-$V-getnameinfo.patch
# the scp and scp3 tests copy their reference tree with cp -RL, which the
# IRIX cp does not know: GNU tar -h instead (tests only)
patch -p1 -s < $K/openssh-$V-regress-cp.patch
find . -name '*.orig' -print | xargs rm -f

# gcc, as decided for the security tools (-ftrapv, which configure adds;
# chacha20-poly1305 faster than with MIPSpro in Mattieu's measures).
# libcrypto is the shared one of brim_libressl, which needs libpthread
# itself. configure runs with bash: with the IRIX sh its printf goes past
# ncargs (Mattieu's notes). --with-default-path: without it USER_PATH
# ends with an empty element, the current directory.
# libcrypto brings libpthread: -D_SGI_MP_SOURCE, or errno is the global
# one here and the one of the thread in the libc (mkdist errno check)
CC="$G -mabi=n32 -mips4" CFLAGS="-O2 -std=gnu99 -mtune=r12000" \
CPPFLAGS="-I$B/include -D_SGI_MP_SOURCE -DIRIX_GETNAMEINFO_HACK" LDFLAGS="-L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --sysconfdir=$B/etc/ssh \
	--with-privsep-path=/var/empty --with-xauth=/usr/bin/X11/xauth \
	--without-pie --disable-pkcs11 --disable-security-key \
	--with-default-path=/usr/sbin:/usr/bsd:/sbin:/usr/bin:/usr/bin/X11:$B/bin \
	--with-superuser-path=/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc:/usr/bin/X11:$B/bin
# the checks of Mattieu's notes
grep '^#define WITH_OPENSSL 1' config.h
grep '^#define BROKEN_SNPRINTF 1' config.h
grep '^CFLAGS=.*-ftrapv' Makefile > /dev/null
egrep 'USER_PATH|SUPERUSER_PATH' config.h
egrep 'PATH "[^"]*(::|:")' config.h && \
	{ echo "build.sh: empty element in a default PATH" >&2; exit 1; }
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log; exit 1; }
grep -i 'implicit declaration' $W/make.log && \
	{ echo "build.sh: implicit declaration" >&2; exit 1; }
./ssh -V
# the getnameinfo wrapper is in the programs
for p in sshd ssh; do
	nm -B $p | grep " T sshirix_getnameinfo$" > /dev/null ||
		{ echo "build.sh: $p without sshirix_getnameinfo" >&2; exit 1; }
done
./ssh -Q kex | egrep 'mlkem|sntrup'
./ssh -Q key | egrep 'mldsa|ed25519'
# a printf with %zu (generic SSHFP record): first line SHA-1, so
# 2 + 20 bytes; ulimit -f stops a printf that writes without end (in a
# file: it does not limit a pipe)
./ssh-keygen -q -t ed25519 -N '' -C '' -f $W/zu_key
(ulimit -f 4; ./ssh-keygen -r h -g -f $W/zu_key.pub > $W/zu.out 2>&1) || true
x=`sed -n 1p $W/zu.out`
echo "$x"
case "$x" in
'h IN TYPE44 \# 22 04 01 '*) ;;
*) echo "build.sh: ssh-keygen -r -g is wrong (printf %zu?)" >&2; exit 1 ;;
esac
rm -f $W/zu_key $W/zu_key.pub $W/zu.out

if [ -n "$CHECK" ]; then
	# ssh-agent and some tests write in $TMPDIR, /tmp by default
	mkdir -p $W/tmp
	TMPDIR=$W/tmp
	export TMPDIR
	# ssh-tty drives tmux, which puts its socket in TMUX_TMPDIR
	TMUX_TMPDIR=$W/tmp
	export TMUX_TMPDIR
	: > $W/check.log
	: > $W/check.sum
	touch $W/tmp/marker
	# the IRIX /bin/sh (configure's choice) is not POSIX enough
	T="TEST_SHELL=$B/bin/bash"
	L=${CHECK_LTESTS:-`awk '/^LTESTS=/,/^$/' regress/Makefile | \
		sed -e 's/LTESTS=//' -e 's/\\\\//'`}
	for t in file-tests unit $L; do
		case $t in
		file-tests|unit) set -- gmake $t "$T" ;;
		*) set -- gmake t-exec "LTESTS=$t" "$T" ;;
		esac
		echo "=== $t" >> $W/check.log
		"$@" >> $W/check.log 2>&1 < /dev/null &
		p=$!
		# watchdog: 30 minutes for one test, 4 hours for the unit
		# tests (all the test programs: test_sshkey and test_kex take
		# long on an R12000 at 400 MHz)
		lim=1800
		if [ $t = unit ]; then lim=14400; fi
		( i=0
		  while kill -0 $p 2> /dev/null; do
			sleep 10
			i=`expr $i + 10`
			if [ $i -ge $lim ]; then
				echo "=== $t: killed after $lim seconds"
				kill -TERM $p
				break
			fi
		  done ) < /dev/null >> $W/check.log 2>&1 &
		if wait $p; then r=PASS; else r=FAIL; fi
		wait
		# a test sshd left behind
		if [ -f regress/pidfile ]; then
			kill `cat regress/pidfile` 2> /dev/null || true
			rm -f regress/pidfile
		fi
		echo "$r: $t" >> $W/check.sum
	done
	echo "`grep -c '^PASS' $W/check.sum` passed, `grep -c '^FAIL' $W/check.sum` failed"
	grep '^FAIL' $W/check.sum || true
	# sshd writes /tmp/sshauth.* (ExposeAuthInfo) whatever TMPDIR says,
	# and agent-restrict runs it as a ProxyCommand that ssh ends with
	# SIGHUP when the session is over, sometimes before sshd removes it
	echo "files left in /tmp and /var/tmp:"
	find /tmp /var/tmp -user `id -un` -newer $W/tmp/marker -print 2> /dev/null || true
fi

rm -rf $S
gmake install-nokeys DESTDIR=$S
rm -rf $S/var
# start script (after Mattieu's /etc/init.d/openssh), its rc links and its
# chkconfig flag, off when installed (only one sshd on port 22)
mkdir -p $S/etc/init.d $S/etc/rc0.d $S/etc/rc2.d $S/etc/config
cp $K/brim_sshd.init $S/etc/init.d/brim_sshd
chmod 755 $S/etc/init.d/brim_sshd
ln -s ../init.d/brim_sshd $S/etc/rc2.d/S98brim_sshd
ln -s ../init.d/brim_sshd $S/etc/rc0.d/K02brim_sshd
echo off > $S/etc/config/brim_sshd
# end of the start script
cd $S$B
# ssh-keysign is installed setuid root: it only serves host-based
# authentication (EnableSSHKeysign, off by default). mkidb gives it mode
# 0755: the package installs it without the setuid bit.
strip bin/* sbin/* libexec/*
mkdir -p src/brim_openssh
cp $D/dl/openssh-$V.tar.gz $K/openssh-$V-printf-zu.patch \
	$K/openssh-$V-getnameinfo.patch $K/openssh-$V-regress-cp.patch \
	$K/brim_sshd.init src/brim_openssh/
