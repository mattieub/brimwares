#!/bin/sh
# test.sh: the test suite of SQLite 3.55.0 for brim_sqlite. The full
# source tree (sqlite-src, with the Tcl tests) is built as build.sh
# builds the amalgamation (brim_gcc 4.7.4, the same flags and options),
# over brim_tcl; testfixture runs test/veryquick.test. Not run by
# build.sh: it takes hours on an Octane.
set -e
V=3550000
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
B=/usr/brimbelle
W=$D/build/sqlite-test
PATH=$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
unzip -q $D/dl/sqlite-src-$V.zip
cd sqlite-src-$V
CC=$B/gcc-4.7/bin/gcc \
CFLAGS="-mabi=n32 -mips4 -mtune=r12000 -O2 -std=gnu99 -D_SGI_MP_SOURCE -Werror=implicit-function-declaration" \
CPPFLAGS="-D_SGI_SOURCE -D_SC_NPROCESSORS_ONLN=_SC_NPROC_ONLN" \
LDFLAGS="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --all \
	--with-tcl=$B/lib32 --with-tclsh=$B/bin/tclsh8.6 \
	> $W/configure.log 2>&1 || { tail -30 $W/configure.log >&2; exit 1; }
egrep -i 'tcl|pthread' $W/configure.log | head || true
# _SC_NPROCESSORS_ONLN (test1.c) is _SC_NPROC_ONLN on IRIX.
# T.cc.sqlite.extras without -D_HAVE_SQLITE_CONFIG_H: the amalgamation of
#   build.sh does not use sqlite_cfg.h (its Makefile does not define it),
#   so the code tested is the code shipped (no pread64 either, which the
#   headers of IRIX do not declare to gcc).
M="LDFLAGS.pthread=-lpthread T.cc.sqlite.extras=-DBUILD_sqlite"
# the amalgamation, with the sqlite3.c part of the patch of build.sh (the
# alignment of the FTS5 tombstone pages), and ext/misc/csv.c (the CSV
# virtual table of the tests: its i64 lengths aligned)
gmake $M sqlite3.c > $W/amalg.log 2>&1 || { tail -30 $W/amalg.log >&2; exit 1; }
GIT_CEILING_DIRECTORIES=$D/build git apply -p1 --include=sqlite3.c --include=ext/misc/csv.c \
	$D/pkg/brim_sqlite/sqlite-3.55.0-irix.patch
grep -n "brimbelle: p aligned" sqlite3.c
gmake $M testfixture > $W/make.log 2>&1 || {
	tail -30 $W/make.log >&2; exit 1; }
elfdump -L testfixture | egrep 'NEEDED|RPATH'
# veryquick.test ends with "N errors out of M tests"
r=0
t0=`perl -e "print time"`
./testfixture test/veryquick.test > $W/veryquick.log 2>&1 || r=$?
t1=`perl -e "print time"`
echo "veryquick.test: `expr $t1 - $t0` s, exit $r"
tail -5 $W/veryquick.log
exit $r
