#!/bin/sh
# build.sh: build GNU sed 4.10 for brim_sed with MIPSpro, brim_bash and
# brim_gmake, and install it in stage/brim_sed.
# CHECK=1 also runs the test suite; its two perl tests need perl 5.8 or
# later (the IRIX perl 5.004 is too old): PERL=/path/to/perl, which
# configure then uses for them (test time only).
set -e
V=4.10
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_sed
S=$D/stage/brim_sed
B=/usr/brimbelle
W=$D/build/sed
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/sed-$V.tar.gz | tar xf -
cd sed-$V
# gnulib wchar.h and getprogname.c on IRIX; %jd and %td, which the IRIX
# printf does not know, in sed's own messages
patch -p1 -s < $K/sed-$V-irix.patch
find . -name '*.orig' -print | xargs rm -f

CC=c99 CFLAGS="-n32 -mips4 -O2 -diag_error 1035,1196" LDFLAGS=-n32 \
bash ./configure --prefix=$B --disable-nls --disable-dependency-tracking \
	--without-selinux
# gnulib-tests (tests of the gnulib replacements) does not build on IRIX:
# only po and sed itself
gmake SUBDIRS="po ."

if [ -n "$CHECK" ]; then
	gmake check SUBDIRS="po ." > $W/check.log 2>&1 || true
	egrep '^# (TOTAL|PASS|SKIP|FAIL)|^(FAIL|ERROR):' $W/check.log || true
fi

rm -rf $S
gmake install SUBDIRS="po ." DESTDIR=$S
cd $S$B
rm -rf share/info
/usr/bin/strip bin/sed
ln -s sed bin/gsed
mkdir -p src/brim_sed
cp $D/dl/sed-$V.tar.gz $K/sed-$V-irix.patch src/brim_sed/
