#!/bin/sh
# build.sh: build the single player iortcw (git 438e7d4) for brim_iortcw
# and install it in stage/brim_iortcw. MIPSpro 7.4.4m c99 and CC (the
# splines are C++), n32, MIPS IV, with Makefile.irix of the IRIX patch,
# against the installed brim_sdl2, brim_zlib and brim_libjpeg headers.
# gmake and tar of brimbelle: nothing of Nekoware at build time nor at
# run time. The multiplayer half of the source (MP) is not built.
# The desktop icon: brim_iortcw.ftr (type matched by name and ELF header)
# and a badge drawn from SP/misc/iortcw.svg by mkfti.pl (perl of
# brim_perl), checked with the IRIX fftr (desktop_base.sw.FileTypingRules).
# CHECK=1 build.sh also reads every entry of the pk3 files of $PK3DIR
# through the unzip.c and ioapi.c of the game, and loads the first map
# (escape1) in a dedicated server built for the test (needs the game data
# in $PK3DIR, default /docs/claude/main; nothing of it is shipped).
# build.sh again: build again in the tree of the last build, keeping its
# objects. The SP half of the sources is unpacked and patched apart, and
# the files that differ are copied into the tree (a changed .c file is
# compiled again; Makefile.irix has no dependencies on the headers).
# Every object depends on SP/Makefile.irix: if it changed, everything is
# compiled again, unless RMOBJ names the object directories (under
# SP/build/) that the change concerns: then only those are removed and
# compiled again, and the new Makefile.irix keeps the date of the old
# one.
set -e
G=438e7d413b5f7277187c35b032eb0ef9093ae778
V=438e7d4
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) and the tests write their temporary
# files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_iortcw
S=$D/stage/brim_iortcw
B=/usr/brimbelle
PK3DIR=${PK3DIR:-/docs/claude/main}
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

cd $D/build
if [ "$1" = again ] && [ -d iortcw-$G/SP/build ]; then
	T=$D/build/iortcw-$G
	A=$D/build/iortcw-again
	rm -rf $A
	mkdir -p $A
	cd $A
	# the patch changes SP only
	gzip -dc $D/dl/iortcw-$V.tar.gz | tar xf - iortcw-$G/SP
	cd iortcw-$G
	/usr/sbin/patch -p1 < $K/iortcw-$V-irix.patch > $A/patch.log 2>&1
	if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi
	find . -type f -print | sort > $A/files
	for f in `cat $A/files`; do
		if cmp -s $f $T/$f; then continue; fi
		echo "again: $f"
		mkdir -p `dirname $T/$f`
		if [ $f = ./SP/Makefile.irix ] && [ -n "$RMOBJ" ]; then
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
		echo "again: rm -rf SP/build/$o"
		rm -rf SP/build/$o
	done
else
	rm -rf iortcw-$G pax_global_header
	gzip -dc $D/dl/iortcw-$V.tar.gz > iortcw-$V.tar
	tar xf iortcw-$V.tar
	rm -f iortcw-$V.tar pax_global_header
	cd iortcw-$G
	/usr/sbin/patch -p1 < $K/iortcw-$V-irix.patch
	if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi
fi
cd SP

gmake -f Makefile.irix PREFIX=$B all

if [ -n "$CHECK" ]; then
	L=$D/build/iortcw-check.log
	gmake -f Makefile.irix PREFIX=$B PK3DIR=$PK3DIR check > $L 2>&1 || echo "pk3check FAILED" >> $L
	# fs_basepath has the data, the native qagame comes from the build
	# tree (fs_homepath): a dedicated server loads escape1, then quits
	gmake -f Makefile.irix PREFIX=$B server >> $L 2>&1
	H=$D/build/iortcw-home
	rm -rf $H; mkdir -p $H/main
	cp build/main/*.so $H/main/
	./build/iowolfspded +set fs_basepath `dirname $PK3DIR` +set fs_homepath $H \
		+map escape1 +wait 100 +quit >> $L 2>&1 || echo "iowolfspded FAILED" >> $L
	rm -rf $H
fi

rm -rf $S
gmake -f Makefile.irix PREFIX=$B DESTDIR=$S install
# desktop icon in the vendor directory of the IRIX desktop
F=$S/usr/lib/filetype/install
mkdir -p $F/iconlib
cp $K/brim_iortcw.ftr $F/
perl $K/mkfti.pl misc/iortcw.svg > $F/iconlib/brim_iortcw.fti
# compile it as /usr/lib/filetype would: no warning allowed
C=$D/build/iortcw-ftrcheck
rm -rf $C
mkdir -p $C/iconlib $C/install/iconlib
cp /usr/lib/filetype/iconlib/generic.exec.open.fti \
	/usr/lib/filetype/iconlib/generic.exec.closed.fti $C/iconlib/
cp $F/brim_iortcw.ftr $C/install/
cp $F/iconlib/*.fti $C/install/iconlib/
(cd $C/install && /usr/sbin/fftr -o ../check.otr brim_iortcw.ftr) > $C/fftr.log 2>&1
if [ -s $C/fftr.log ]; then cat $C/fftr.log >&2; exit 1; fi
rm -rf $C
# the client in the Games page of the Icon Catalog: a relative link, as
# the other products have, named iowolfsp (the name brim_iortcw.ftr
# matches)
GP=$S/usr/lib/desktop/iconcatalog/pages/C/Games
mkdir -p $GP
ln -s ../../../../../../brimbelle/bin/iowolfsp $GP/iowolfsp
mkdir -p $S$B/dist
cp $K/mkfti.pl $S$B/dist/brim_iortcw.mkfti.pl
# the client has libpthread (through SDL): no global errno in it nor in
# the libraries it needs
sh $D/tools/errnocheck.sh $S > $D/build/iortcw-errno.list
if [ -s $D/build/iortcw-errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $D/build/iortcw-errno.list >&2; exit 1
fi
rm -f $D/build/iortcw-errno.list
mkdir -p $S$B/src/brim_iortcw
cp $D/dl/iortcw-$V.tar.gz $K/iortcw-$V-irix.patch $S$B/src/brim_iortcw/
