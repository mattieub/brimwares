#!/bin/sh
# build.sh: build libevent 2.1.13 for brim_libevent with MIPSpro,
# brim_bash and brim_gmake, and install it in stage/brim_libevent.
# CHECK=1 also runs the test suite (results in build/libevent/check.log).
set -e
V=2.1.13
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libevent
S=$D/stage/brim_libevent
B=/usr/brimbelle
W=$D/build/libevent
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/libevent-$V-stable.tar.gz | tar xf -
cd libevent-$V-stable
# %zu and %zd, unknown to the IRIX printf: EV_SIZE_FMT (an empty
# Content-Length in every HTTP message), a warning and a test message
patch -p1 -s < $K/libevent-$V-irix.patch
find . -name '*.orig' -print | xargs rm -f

# No /dev/poll: on IRIX it does not report activity on ptys (tmux hangs,
# see Mattieu's notes); libevent uses poll() instead.
# cc-3970 (pointer converted to an integer of the same size) is harmless
# in n32.
ac_cv_header_sys_devpoll_h=no \
CC=c99 CFLAGS="-n32 -mips4 -O2 -diag_error 1035,1196 -woff 3970" \
LDFLAGS=-n32 bash ./configure --prefix=$B --libdir=$B/lib32 \
	--disable-dependency-tracking --disable-openssl --disable-samples \
	--disable-debug-mode
gmake

if [ -n "$CHECK" ]; then
	# test.sh for each method (gmake check stops at the first one that
	# fails); some HTTP tests take 45 s here, over the 30 s default timeout
	gmake check TESTS= > /dev/null
	: > $W/check.log
	for b in POLL SELECT; do
		REGRESS_ARGS="--timeout 120" TEST_OUTPUT_FILE=$W/check.log \
			sh ./test/test.sh -b $b || true
	done
	egrep 'TESTS FAILED|tests ok|FAILED\]' $W/check.log || true
fi

rm -rf $S
gmake install DESTDIR=$S
cd $S$B
# event_rpcgen.py needs Python, which IRIX does not have
rm -f bin/event_rpcgen.py lib32/*.la
rmdir bin 2>/dev/null || true
mkdir -p src/brim_libevent
cp $D/dl/libevent-$V-stable.tar.gz $K/libevent-$V-irix.patch \
	src/brim_libevent/
