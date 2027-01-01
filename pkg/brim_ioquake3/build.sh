#!/bin/sh
# build.sh: build ioquake3 (git 52088b9) for brim_ioquake3 and install it in
# stage/brim_ioquake3. MIPSpro 7.4.4m c99, n32, MIPS IV, with Makefile.irix
# of the IRIX patch, against the installed brim_sdl2 and brim_curl headers.
# gmake and tar of brimbelle: nothing of Nekoware at build time nor at
# run time.
# The desktop icons: brim_ioquake3.ftr (types matched by name and ELF
# header) and two badges drawn from misc/quake3.svg by mkfti.pl (perl of
# brim_perl), checked with the IRIX fftr (desktop_base.sw.FileTypingRules).
# CHECK=1 build.sh also inflates the pk3 files of $PK3DIR with the built
# zlib and runs a short dedicated server game with bots (needs the game
# data in $PK3DIR, default /docs/claude/baseq3; nothing of it is shipped).
# build.sh again: build again in the tree of the last build, keeping its
# objects. The sources are unpacked and patched apart, and the files
# that differ are copied into the tree (a changed .c file is compiled
# again; Makefile.irix has no dependencies on the headers). Every object
# depends on Makefile.irix: if it changed, everything is compiled again,
# unless RMOBJ names the object directories (under build/) that the
# change concerns: then only those are removed and compiled again, and
# the new Makefile.irix keeps the date of the old one.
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
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

cd $D/build
if [ "$1" = again ] && [ -d ioq3-$G/build ]; then
	T=$D/build/ioq3-$G
	A=$D/build/ioq3-again
	rm -rf $A
	mkdir -p $A
	cd $A
	gzip -dc $D/dl/ioq3-$V.tar.gz | tar xf -
	cd ioq3-$G
	/usr/sbin/patch -p1 < $K/ioq3-$V-irix.patch > $A/patch.log 2>&1
	if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi
	find . -type f -print | sort > $A/files
	for f in `cat $A/files`; do
		if cmp -s $f $T/$f; then continue; fi
		echo "again: $f"
		mkdir -p `dirname $T/$f`
		if [ $f = ./Makefile.irix ] && [ -n "$RMOBJ" ]; then
			touch -r $T/$f $A/date
			cp $f $T/$f
			touch -r $A/date $T/$f
		else
			cp $f $T/$f
		fi
	done
	cd $T
	rm -rf $A
	for o in $RMOBJ; do
		echo "again: rm -rf build/$o"
		rm -rf build/$o
	done
else
	rm -rf ioq3-$G pax_global_header
	gzip -dc $D/dl/ioq3-$V.tar.gz > ioq3-$V.tar
	tar xf ioq3-$V.tar
	rm -f ioq3-$V.tar pax_global_header
	cd ioq3-$G
	/usr/sbin/patch -p1 < $K/ioq3-$V-irix.patch
	if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi
fi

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
# desktop icons in the vendor directory of the IRIX desktop
F=$S/usr/lib/filetype/install
mkdir -p $F/iconlib
cp $K/brim_ioquake3.ftr $F/
perl $K/mkfti.pl misc/quake3.svg client > $F/iconlib/brim_ioquake3.fti
perl $K/mkfti.pl misc/quake3.svg server > $F/iconlib/brim_ioq3ded.fti
# compile them as /usr/lib/filetype would: no warning allowed
C=$D/build/ioq3-ftrcheck
rm -rf $C
mkdir -p $C/iconlib $C/install/iconlib
cp /usr/lib/filetype/iconlib/generic.exec.open.fti \
	/usr/lib/filetype/iconlib/generic.exec.closed.fti $C/iconlib/
cp $F/brim_ioquake3.ftr $C/install/
cp $F/iconlib/*.fti $C/install/iconlib/
(cd $C/install && /usr/sbin/fftr -o ../check.otr brim_ioquake3.ftr) > $C/fftr.log 2>&1
if [ -s $C/fftr.log ]; then cat $C/fftr.log >&2; exit 1; fi
rm -rf $C
# the client in the Games page of the Icon Catalog: a relative link, as
# the other products have, named ioquake3 (the name brim_ioquake3.ftr
# matches)
G=$S/usr/lib/desktop/iconcatalog/pages/C/Games
mkdir -p $G
ln -s ../../../../../../brimbelle/bin/ioquake3 $G/ioquake3
mkdir -p $S$B/dist
cp $K/mkfti.pl $S$B/dist/brim_ioquake3.mkfti.pl
# the client has libpthread (through SDL): no global errno in it nor in
# the libraries it needs (brim_sdl2 2.32.8-2 or later must be installed)
sh $D/tools/errnocheck.sh $S > $D/build/ioq3-errno.list
if [ -s $D/build/ioq3-errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $D/build/ioq3-errno.list >&2; exit 1
fi
rm -f $D/build/ioq3-errno.list
mkdir -p $S$B/src/brim_ioquake3
cp $D/dl/ioq3-$V.tar.gz $K/ioq3-$V-irix.patch $S$B/src/brim_ioquake3/
