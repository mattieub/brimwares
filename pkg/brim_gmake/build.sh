#!/bin/sh
# build.sh: build GNU make 4.4.1 for brim_gmake with MIPSpro and the IRIX
# tools only (no make is needed: make's own build.sh compiles it), and
# install it in stage/brim_gmake as /usr/brimbelle/bin/gmake.
# CHECK=1 also runs the test suite; it needs perl 5.8 or later (the IRIX
# perl 5.004 is too old): PERL=/path/to/perl, default perl in PATH.
set -e
V=4.4.1
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_gmake
S=$D/stage/brim_gmake
B=/usr/brimbelle
W=$D/build/gmake
PATH=/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/make-$V.tar.gz | tar xf -
cd make-$V
# IRIX has no O_CLOEXEC (gnulib getloadavg)
patch -p1 < $K/make-$V-irix.patch
rm -f lib/getloadavg.c.orig

CC=c99 CFLAGS="-n32 -mips4 -O2 -diag_error 1035,1196" LDFLAGS=-n32 \
/bin/sh ./configure --prefix=$B --disable-nls --without-guile \
	--disable-dependency-tracking
# build.sh needs a POSIX shell: the IRIX shell runs it only when it is
# called as ksh (as sh, its get_mk_var function fails)
/bin/ksh ./build.sh

if [ -n "$CHECK" ]; then
	(cd tests && ${PERL:-perl} ./run_make_tests.pl -srcdir .. -make ../make) \
		> $W/check.log 2>&1 || true
	tail -5 $W/check.log
fi

rm -rf $S
mkdir -p $S$B/bin $S$B/share/man/man1 $S$B/src/brim_gmake
cp make $S$B/bin/gmake
/usr/bin/strip $S$B/bin/gmake
chmod 755 $S$B/bin/gmake
cp doc/make.1 $S$B/share/man/man1/gmake.1
cp $D/dl/make-$V.tar.gz $K/make-$V-irix.patch $S$B/src/brim_gmake/
