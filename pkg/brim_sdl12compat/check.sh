#!/bin/sh
# check.sh: build the SDL 1.2 test programs of sdl12-compat against the
# staged headers and library (and the installed brim_sdl2), and run the
# ones that need no screen, with the dummy video and audio drivers.
# Called by build.sh when CHECK is set; output in build/sdl12compat-check.log.
V=1.2.78
D=${BRIM:-$HOME/brimbelle}
S=$D/stage/brim_sdl12compat
B=/usr/brimbelle
T=$D/build/sdl12-compat-release-$V/test
O=$D/build/sdl12compat-tests
L=$D/build/sdl12compat-check.log
rm -rf $O; mkdir -p $O
cd $O
# the flags of sdl-config --cflags, and the staged library
CC="c99 -n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_SOURCE -diag_error 1035,1196 -I$S$B/include/SDL -D_REENTRANT -D_SGI_MP_SOURCE"
LIBS="-L$S$B/lib32 -rpath $S$B/lib32 -lSDL -lm"
SDL_VIDEODRIVER=dummy; SDL_AUDIODRIVER=dummy; export SDL_VIDEODRIVER SDL_AUDIODRIVER
: > $L
TESTS="testver testplatform testerror testthread testsem testtimer testfile testcdrom testvidinfo testkeys testiconv"
for t in $TESTS; do
	$CC -o $O/$t $T/$t.c $LIBS >> $L 2>&1 || echo "BUILD FAIL $t" >> $L
done
# run from the test directory: testiconv reads utf8.txt
cd $T
for t in $TESTS; do
	[ -x $O/$t ] || continue
	case $t in
	testsem) a=2 ;;
	testiconv) a=utf8.txt ;;
	*) a= ;;
	esac
	echo "=== $t $a" >> $L
	$O/$t $a >> $L 2>&1; echo "rc=$?" >> $L
done
egrep "^===|^rc=|BUILD FAIL" $L
