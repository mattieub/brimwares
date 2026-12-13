#!/bin/sh
# build.sh: build ioquake3 (git 52088b9) for brim_ioquake3 and install it in
# stage/brim_ioquake3. MIPSpro 7.4.4m c99, n32, MIPS IV, with Makefile.irix
# of the IRIX patch, against the installed brim_sdl2 and brim_curl headers.
# GNU make comes from Nekoware at build time only.
# CHECK=1 build.sh also inflates the pk3 files of $PK3DIR with the built
# zlib and runs a short dedicated server game with bots (needs the game
# data in $PK3DIR, default /docs/claude/baseq3; nothing of it is shipped).
set -e
G=52088b9eae247d8e321c8dc1fb49a879652854f9
V=52088b9
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_ioquake3
S=$D/stage/brim_ioquake3
B=/usr/brimbelle
PK3DIR=${PK3DIR:-/docs/claude/baseq3}
PATH=$B/bin:/usr/nekoware/bin:$PATH; export PATH

cd $D/build
rm -rf ioq3-$G pax_global_header
gzip -dc $D/dl/ioq3-$V.tar.gz > ioq3-$V.tar
tar xf ioq3-$V.tar
rm -f ioq3-$V.tar pax_global_header
cd ioq3-$G
/usr/sbin/patch -p1 < $K/ioq3-$V-irix.patch
if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi

gmake -f Makefile.irix PREFIX=$B all

if [ -n "$CHECK" ]; then
	L=$D/build/ioq3-check.log
	gmake -f Makefile.irix PREFIX=$B PK3DIR=$PK3DIR check > $L 2>&1 || echo "pk3check FAILED" >> $L
	# fs_basepath has the data, the native modules come from the build
	# tree (fs_homepath): a dedicated server with bots, then quit
	H=$D/build/ioq3-home
	rm -rf $H; mkdir -p $H/baseq3
	cp build/baseq3/*.so $H/baseq3/
	./build/ioq3ded +set fs_basepath `dirname $PK3DIR` +set fs_homepath $H \
		+set sv_pure 0 +set bot_minplayers 4 +map q3dm17 \
		+wait 200 +status +quit >> $L 2>&1 || echo "ioq3ded FAILED" >> $L
fi

rm -rf $S
gmake -f Makefile.irix PREFIX=$B DESTDIR=$S install
mkdir -p $S$B/src/brim_ioquake3
cp $D/dl/ioq3-$V.tar.gz $K/ioq3-$V-irix.patch $S$B/src/brim_ioquake3/
