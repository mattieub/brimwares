#!/bin/sh
# build.sh: build GNU m4 1.4.21 for brim_m4 with MIPSpro, brim_bash and
# brim_gmake, and install it in stage/brim_m4. Nothing of Nekoware.
# CHECK=1 also runs the test suite of m4 (checks: the examples of the
# manual).
set -e
V=1.4.21
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) and the tests write their temporary
# files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_m4
S=$D/stage/brim_m4
B=/usr/brimbelle
W=$D/build/m4
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/m4-$V.tar.gz | tar xf -
cd m4-$V
# gnulib wchar.h and getprogname.c on IRIX (as in brim_sed); float.c: the
# MIPS signalling NaNs and the long double of IRIX, for MIPSpro;
# stdckdint.in.h: no "!" on a (bool) cast with MIPSpro (as in brim_tar)
patch -p1 -s < $K/m4-$V-irix.patch
find . -name '*.orig' -print | xargs rm -f

# --disable-threads: m4 is single-threaded; no libpthread.
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle object
#   (the same errno without libpthread).
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
CC=c99 CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196" \
LDFLAGS=-n32 \
bash ./configure --prefix=$B --disable-nls --disable-dependency-tracking \
	--disable-threads
# tests (the tests of the gnulib replacement functions) does not build on
# IRIX (header order: timespec_t, pselect): left out; checks holds the
# tests of m4 itself (the examples of the manual)
SUBDIRS=". examples lib src doc checks po"
# LIBPMULTITHREAD=: gnulib puts -lpthread in LDADD even with
# --disable-threads, though no object of m4 calls pthread
G="gmake LIBPMULTITHREAD="
$G SUBDIRS="$SUBDIRS"

if [ -n "$CHECK" ]; then
	$G check SUBDIRS="$SUBDIRS" > $W/check.log 2>&1 || true
	egrep '^# (TOTAL|PASS|SKIP|XFAIL|FAIL|XPASS|ERROR)|^(FAIL|ERROR|XPASS):|^Failed|^Skipped|^All checks|checks? failed' $W/check.log || true
fi

rm -rf $S
$G install SUBDIRS="$SUBDIRS" DESTDIR=$S
cd $S$B
rm -rf share/info
/usr/bin/strip bin/m4
# gm4: the name autoconf, bison and others look for first
ln -s m4 bin/gm4
if elfdump -Dl bin/m4 | grep libpthread; then
	echo "build.sh: m4 is linked with libpthread" >&2; exit 1
fi
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
mkdir -p src/brim_m4
cp $D/dl/m4-$V.tar.gz $K/m4-$V-irix.patch src/brim_m4/
