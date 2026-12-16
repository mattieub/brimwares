#!/bin/sh
# check.sh: build SDL2 test programs against the staged library and run the
# ones that need no screen, with the dummy video and audio drivers.
# Called by build.sh when CHECK is set; output in build/sdl2-check.log.
V=2.32.8
D=${BRIM:-$HOME/brimbelle}
S=$D/stage/brim_sdl2
B=/usr/brimbelle
T=$D/build/SDL2-$V/test
O=$D/build/sdl2-tests
L=$D/build/sdl2-check.log
rm -rf $O; mkdir -p $O
# c99 leaves .o files in the current directory when given several sources
cd $O
CC="c99 -n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_SOURCE -diag_error 1035,1196 -I$S$B/include/SDL2 -D_REENTRANT -D_SGI_MP_SOURCE -DHAVE_OPENGL"
LIBS="-L$S$B/lib32 -rpath $S$B/lib32 -lSDL2_test -lSDL2main -lSDL2 -lm"
SDL_VIDEODRIVER=dummy; SDL_AUDIODRIVER=dummy; export SDL_VIDEODRIVER SDL_AUDIODRIVER
: > $L
# build: testautomation is several files; the others are one file each
$CC -o $O/testautomation $T/testautomation*.c $LIBS >> $L 2>&1 || echo "BUILD FAIL testautomation" >> $L
for t in testatomic testthread testtimer testver testplatform testqsort testsem \
	testlock testerror testfilesystem testlocale testaudioinfo testdisplayinfo \
	testevdev testbounds testhittesting testgl2 testsprite2; do
	if [ -f $T/$t.c ]; then
		$CC -o $O/$t $T/$t.c $T/testutils.c $LIBS >> $L 2>&1 || echo "BUILD FAIL $t" >> $L
	fi
done
# run: testautomation needs testautomation's resources in the current dir
cd $T
echo "=== testautomation" >> $L
$O/testautomation >> $L 2>&1; echo "rc=$?" >> $L
for t in testatomic testthread testtimer testver testplatform testqsort \
	testfilesystem testlocale testaudioinfo testdisplayinfo testbounds; do
	[ -x $O/$t ] || continue
	echo "=== $t" >> $L
	$O/$t >> $L 2>&1; echo "rc=$?" >> $L
done
egrep "^===|^rc=|BUILD FAIL|Suite Summary|Run Summary|>>> Test .*: (Failed|Skipped)" $L
