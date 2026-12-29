#!/bin/sh
# build.sh: build nPth 1.8 (the threads of GnuPG: POSIX threads that run
# one at a time, under a lock released around the calls that block) for
# brim_npth with MIPSpro, and install it in stage/brim_npth;
# run its tests (gmake check).
# "build.sh again": go on in the tree of the last run.
set -e
V=1.8
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_npth
S=$D/stage/brim_npth
B=/usr/brimbelle
W=$D/build/npth
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
OV=${OVROOT:-$D/build/overlay}$B
# MIPSpro, as the other GnuPG packages (see brim_libgpg_error); -D_SGI_MP_SOURCE:
# the errno of the thread (*__oserror()), which nPth saves and restores
# around its lock
F="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196,1189"

if [ "$1" = again ] && [ -f $W/npth-$V/config.status ]; then
	cd $W/npth-$V
else
rm -rf $W
mkdir -p $W
cd $W
bunzip2 -c $D/dl/npth-$V.tar.bz2 | tar xf -
cd npth-$V
if [ -f $K/npth-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/npth-$V-irix.patch
	find . -name "*.orig" -print | xargs rm -f
fi
CC="c99 -n32" CFLAGS="$F" CPPFLAGS="-I$B/include" \
LDFLAGS="-L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --mandir=$B/share/man \
	--disable-static --disable-dependency-tracking --disable-silent-rules \
	> $W/configure.out 2>&1 || { tail -30 $W/configure.out >&2; exit 1; }
egrep '^checking (for library containing|for pthread|for sem_init|for clock_gettime|host system)' $W/configure.out || true
fi

if gmake > $W/make.log 2>&1; then :; else
	egrep 'error:|c99: ERROR|Error [0-9]|\*\*\*' $W/make.log | sort | uniq -c | sed 30q >&2
	tail -25 $W/make.log >&2
	exit 1
fi
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`"
egrep 'cc-[0-9]+ c99: WARNING' $W/make.log | sed 's/.*\(cc-[0-9]*\) c99: WARNING File = \([^,]*\),.*/\1 \2/' | sort | uniq -c | sort -rn | sed 40q || true

if [ -z "$NOCHECK" ]; then
	if gmake check > $W/check.log 2>&1; then echo "gmake check: PASS"; else echo "gmake check: FAIL"; fi
	egrep '^(PASS|FAIL|ERROR|SKIP|XFAIL|XPASS|# )' $W/check.log | sort | uniq -c | sort -rn | sed 30q || true
	egrep '^(FAIL|ERROR)' $W/check.log | sed 20q || true
fi

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -30 $W/install.log >&2; exit 1; }
. $D/tools/stagecheck.sh

mkdir -p src/brim_npth
cp $D/dl/npth-$V.tar.bz2 src/brim_npth/
if [ -f $K/npth-$V-irix.patch ]; then cp $K/npth-$V-irix.patch src/brim_npth/; fi
cd $S
find . \( -type f -o -type l \) -print | sort
