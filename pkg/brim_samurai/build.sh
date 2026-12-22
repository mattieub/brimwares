#!/bin/sh
# build.sh: build samurai 1.3 (samu, a build tool compatible with ninja,
# in C99) for brim_samurai with MIPSpro c99 and brim_gmake, and install
# it in stage/brim_samurai, with ninja as a link to samu.
# CHECK=1 also runs check.sh of the package (samurai has no test suite).
set -e
V=1.3
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) and the tests write their temporary
# files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_samurai
S=$D/stage/brim_samurai
B=/usr/brimbelle
W=$D/build/samurai
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/samurai-$V.tar.gz | tar xf -
cd samurai-$V
# IRIX: fork() and execve() for posix_spawn(), CLOCK_SGI_CYCLE for
# CLOCK_MONOTONIC, _SC_NPROC_ONLN, the names of 4 signals for strsignal(),
# no %zu (the IRIX printf crashes on it), the C99 snprintf() and vsnprintf()
# (_xpg5_*, given a buffer of one byte where samurai asks for a length)
patch -p1 -s < $K/samurai-$V-irix.patch
find . -name '*.orig' -print | xargs rm -f
# the Makefile passes gcc options (ALL_CFLAGS) and -lrt: clock_gettime()
# is in the IRIX libc. -D_SGI_SOURCE: c99 hides the SGI interfaces
# otherwise. No libpthread: one errno.
gmake CC=c99 \
	ALL_CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_SOURCE -diag_error 1035,1196" \
	LDFLAGS=-n32 LDLIBS= > $W/make.log 2>&1 || { tail -30 $W/make.log; exit 1; }
egrep -i "warning|remark" $W/make.log || true
./samu --version

if [ -n "$CHECK" ]; then
	sh $K/check.sh `pwd`/samu
fi

rm -rf $S
gmake install DESTDIR=$S PREFIX=$B > $W/install.log 2>&1 || { tail -30 $W/install.log; exit 1; }
# meson, CMake and the others run ninja: samu answers for it
ln -s samu $S$B/bin/ninja
mkdir -p $S$B/dist
cp $K/check.sh $S$B/dist/brim_samurai.check.sh
mkdir -p $S$B/src/brim_samurai
cp $D/dl/samurai-$V.tar.gz $K/samurai-$V-irix.patch $S$B/src/brim_samurai/
