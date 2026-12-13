#!/bin/sh
# build.sh: build OpenDoas 6.8.2 for brim_doas with brim_gcc 4.7.4,
# brim_bash, brim_gmake and the IRIX yacc, and install it in
# stage/brim_doas.
# CHECK=1 also checks doas -C with test configurations (the rest needs
# doas installed setuid root: see the release notes).
set -e
V=6.8.2
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_doas
S=$D/stage/brim_doas
B=/usr/brimbelle
W=$D/build/doas
G=$B/gcc-4.7/bin/gcc
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/opendoas-$V.tar.gz | tar xf -
cd opendoas-$V
# Mattieu's patch: IRIX replacements (err, setenv, asprintf, strsep,
# openlog before main) and shadow.c (on IRIX getpwnam() gives root the
# shadow hash, not "x"). It also adds his build-irix.sh, not used here.
patch -p1 -s < $K/opendoas-$V-irix.patch
# the PATH of the commands run (safepath): /usr/bsd and /usr/brimbelle/bin
# added after the IRIX directories (Mattieu, 2026-12-13)
patch -p1 -s < $K/opendoas-$V-safepath.patch
find . -name '*.orig' -print | xargs rm -f

# configure must run under bash: the IRIX /bin/sh breaks config.h
# (Mattieu's notes). The configuration stays /etc/doas.conf.
CC="$G -mabi=n32 -mips4" \
bash ./configure --prefix=$B --sysconfdir=/etc --without-pam --with-shadow
# what build-irix.sh adds; gcc, as decided for the security tools,
# with -mips4 -mtune=r12000 rather than -march=r12000
cat >> config.mk <<X
# --- IRIX additions (brim_doas build.sh) ---
CC = $G
CFLAGS += -mabi=n32 -mips4 -mtune=r12000
CFLAGS += -include libopenbsd/irix-compat.h
LDFLAGS += -mabi=n32
SRCS += libopenbsd/err.c
SRCS += libopenbsd/setenv.c
SRCS += libopenbsd/asprintf.c
SRCS += libopenbsd/strsep.c
SRCS += libopenbsd/irix-init.c
BINGRP = sys
X
cat config.mk
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log; exit 1; }
cat $W/make.log
grep -i 'implicit declaration' $W/make.log && \
	{ echo "build.sh: implicit declaration" >&2; exit 1; }

if [ -n "$CHECK" ]; then
	u=`id -un`
	r=PASS
	printf 'permit %s as root cmd /usr/bin/id\ndeny %s as nobody\n' $u $u \
		> $W/t1.conf
	t() {	# t EXPECTED ARGS...: doas -C must print EXPECTED
		# (the IRIX sh exits under set -e on a failing x=`...`, even with || true)
		x=`./doas -C "$@" 2>&1 || true`
		if [ "$x" = "$e" ]; then echo "ok:   doas -C $* -> $x"
		else echo "FAIL: doas -C $* -> $x (expected $e)"; r=FAIL; fi
	}
	e=permit; t $W/t1.conf /usr/bin/id
	e=deny; t $W/t1.conf /bin/ls
	e=deny; t $W/t1.conf -u nobody /usr/bin/id 2>/dev/null
	printf 'permit\n' > $W/t2.conf
	if ./doas -C $W/t2.conf > $W/t2.out 2>&1; then
		echo "FAIL: a bad configuration is accepted"; r=FAIL
	else
		echo "ok:   bad configuration refused: `head -1 $W/t2.out`"
	fi
	# without the setuid bit, doas must refuse to run
	if ./doas true > $W/t3.out 2>&1; then
		echo "FAIL: doas ran without setuid"; r=FAIL
	else
		echo "ok:   not setuid: `head -1 $W/t3.out`"
	fi
	# the safepath of opendoas-6.8.2-safepath.patch is in the binary
	p=/bin:/sbin:/usr/bin:/usr/sbin:/usr/bsd:/usr/brimbelle/bin:/usr/local/bin:/usr/local/sbin
	if strings doas | grep "^$p\$" > /dev/null; then
		echo "ok:   safepath $p"
	else
		echo "FAIL: safepath is not $p"; r=FAIL
	fi
	echo "$r: doas -C checks"
fi

rm -rf $S
mkdir -p $S$B/bin $S$B/share/man/man1 $S$B/share/man/man5
cp doas $S$B/bin/doas
strip $S$B/bin/doas
cp doas.1 $S$B/share/man/man1/
cp doas.conf.5 $S$B/share/man/man5/
mkdir -p $S$B/src/brim_doas
cp $D/dl/opendoas-$V.tar.gz $K/opendoas-$V-irix.patch \
    $K/opendoas-$V-safepath.patch $S$B/src/brim_doas/
