#!/bin/sh
# build.sh: build mtPaint 3.50.14 (painting program for pixel art and
# photos, GTK 3; a snapshot of its development tree, wjaguar/mtPaint
# commit 8304376 of 2026-03-05, as no release has been made since 3.50 in
# 2020) for brim_mtpaint with gcc 4.7.4 (brim_gcc) and brim_gmake,
# against brim_gtk3, brim_libpng, brim_libjpeg, brim_libtiff, brim_lcms2
# and brim_freetype. Install it in stage/brim_mtpaint and check it; test
# its file formats against the ImageVision tools of IRIX (mtptest.sh),
# and with DISPLAY, show an image in its window.
set -e
V=3.50.14
C=8304376e8861a8a603371b0f188db30f9cafdc17
D=${BRIM:-$HOME/brimbelle}
# the compilers write their temporary files in TMPDIR: keep them out of
# /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_mtpaint
S=$D/stage/brim_mtpaint
B=/usr/brimbelle
W=$D/build/mtpaint
PATH=$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
PKG_CONFIG_PATH=$B/lib32/pkgconfig:$B/share/pkgconfig
export PKG_CONFIG_PATH

# "build.sh again": go on in the tree of the last run (gmake builds what
# is missing or out of date), without unpacking and configuring again
if [ "$1" = again ] && [ -f $W/mtPaint-$C/_conf.txt ]; then
	cd $W/mtPaint-$C
else
rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/mtPaint-$C.tar.gz | tar xf -
cd mtPaint-$C
# the IRIX patch (see brim_mtpaint.txt): the fonts.conf of brimbelle for
# the font directories; no d_type in the struct dirent of IRIX
if [ -f $K/mtpaint-$V-irix.patch ]; then
	patch -p1 < $K/mtpaint-$V-irix.patch > $W/patch.log 2>&1 || { cat $W/patch.log >&2; exit 1; }
fi

# configure is mtPaint's own (not autoconf); bash runs it, as on Linux.
# gcc 4.7 is gnu89 by default: -std=gnu99 (with gnu89, the math.h of IRIX
#   hides round and NAN).
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   program.
# -Werror=implicit-function-declaration: a function used without its
#   declaration (missing on IRIX) stops the build.
# cflags: our CFLAGS as they are ("release" is for x86 and GNU ld).
# gtk3: GTK 3 (brim_gtk3), as Debian and Arch; lcms2, tiff, jpeg: the
#   colour management of ICC profiles, TIFF and JPEG (PNG and GIF are
#   always in); FreeType (text tool) is found by itself.
# nojp2, nowebp: no OpenJPEG, JasPer or libwebp in brimbelle.
# intl: the translations (gettext of brim_gettext); man: the man page.
# Not found by configure, as wanted: mkdtemp() (IRIX has not it: mtPaint
#   makes its temporary directory with tempnam() and mkdir() instead).
# -liconv: font.c calls iconv(), which the iconv.h of brim_libiconv (in
#   $B/include) names libiconv(); configure does not look for it (glibc
#   has iconv in its libc).
CC="gcc -mabi=n32" \
CFLAGS="-mabi=n32 -mips4 -mtune=r12000 -O2 -std=gnu99 -D_SGI_MP_SOURCE -Werror=implicit-function-declaration -I$B/include" \
LDFLAGS="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32 -liconv" \
$B/bin/bash ./configure gtk3 lcms2 tiff jpeg nojp2 nowebp intl man cflags thread \
	--prefix=$B > $W/configure.log 2>&1 || { tail -30 $W/configure.log >&2; exit 1; }
# configure says "Unrecognized option" and stops without error
if egrep 'Unrecognized|Invalid' $W/configure.log >&2; then exit 1; fi
# (its "System GNU/Linux" is only the name of the default branch: the
# gcc and pkg-config of the PATH)
sed -n '/^mtPaint Configuration/,$p' $W/configure.log | egrep -v '^ *$|^---' || true
egrep '^(DEFS|LDFLAG|CFLAG) ' _conf.txt | cut -c1-400
fi

# -k: every error of the build at once
if gmake -k > $W/make.log 2>&1; then :; else
	egrep ': error:|Error [0-9]' $W/make.log | sort | uniq -c >&2
	tail -5 $W/make.log >&2
	exit 1
fi
echo "warnings: `egrep -c ': warning:' $W/make.log || true`"
egrep ': warning:' $W/make.log | sed 's/:[0-9]*:[0-9]*: warning:/: warning:/' |
	sort | uniq -c | sort -rn | cut -c1-200

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
cd $S$B
chmod 755 bin/mtpaint
chmod 644 share/man/man1/mtpaint.1 share/applications/mtpaint.desktop share/pixmaps/mtpaint.png
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in `find . -type f -print | sort`; do
	case "`file $f`" in *ELF*) ;; *) continue ;; esac
	echo "$f:" `elfdump -L $f | egrep 'SONAME|NEEDED|RPATH' | awk '{print $3}'`
	case "`elfdump -L $f | egrep RPATH || true`" in
	*build*|*stage*|*overlay*) echo "build.sh: $f: bad run path" >&2; exit 1 ;;
	esac
done | cut -c1-300
# no path of /usr/local, Nekoware or the build in the files
for f in `find . -type f -print`; do
	if /usr/bin/strings -a $f | egrep "/usr/(local|nekoware)|$D/" > $W/paths.txt; then
		echo "build.sh: $f:" >&2; sort -u $W/paths.txt | sed 5q >&2; exit 1
	fi
done
sh $D/tools/symcheck.sh $S > $W/sym.list ||
	{ echo "build.sh: symbols that no library defines:" >&2; cat $W/sym.list >&2; exit 1; }

# the icon of the IRIX desktop (mtpaint.ftr, mtpaint.fti of mkfti.pl) and
# its links in the Icon Catalog (Applications and MediaTools pages, beside
# the image tools of IRIX), relative as those of IRIX
cd $S
mkdir -p usr/lib/filetype/install/iconlib
perl $K/mkfti.pl usr/lib/filetype/install/iconlib/mtpaint.fti
cp $K/mtpaint.ftr usr/lib/filetype/install/mtpaint.ftr
chmod 644 usr/lib/filetype/install/mtpaint.ftr usr/lib/filetype/install/iconlib/mtpaint.fti
for p in Applications MediaTools; do
	mkdir -p usr/lib/desktop/iconcatalog/pages/C/$p
	ln -s ../../../../../../brimbelle/bin/mtpaint \
		usr/lib/desktop/iconcatalog/pages/C/$p/mtPaint
done
# the rule compiled by fftr, as the exit operation (make -u in
# /usr/lib/filetype) will: no error, no warning
T=$W/ftr
rm -rf $T
mkdir -p $T/install/iconlib $T/iconlib
cp /usr/lib/filetype/iconlib/generic.exec.open.fti /usr/lib/filetype/iconlib/generic.exec.closed.fti $T/iconlib/
cp $K/mtpaint.ftr $T/install/
cp usr/lib/filetype/install/iconlib/mtpaint.fti $T/install/iconlib/
if (cd $T/install && /usr/sbin/fftr mtpaint.ftr -o ../mtpaint.otr) > $W/fftr.out 2>&1; then :; else
	echo "build.sh: fftr:" >&2; cat $W/fftr.out >&2; exit 1
fi
if [ -s $W/fftr.out ]; then
	echo "build.sh: fftr:" >&2; cat $W/fftr.out >&2; exit 1
fi
echo "fftr: mtpaint.ftr ok (`egrep -c vertex usr/lib/filetype/install/iconlib/mtpaint.fti` vertices in the badge)"

# the staged program: its version, the file formats (mtptest.sh), and
# with DISPLAY, an image in its window
$S$B/bin/mtpaint --version > $W/version.txt 2>&1 || { cat $W/version.txt >&2; exit 1; }
echo "mtpaint --version: `cat $W/version.txt`"
sh $K/mtptest.sh $S$B/bin/mtpaint

cd $S$B
mkdir -p src/brim_mtpaint
cp $D/dl/mtPaint-$C.tar.gz $K/mkfti.pl $K/mtpaint.ftr $K/mtptest.sh $K/imgcmp.pl src/brim_mtpaint/
if [ -f $K/mtpaint-$V-irix.patch ]; then cp $K/mtpaint-$V-irix.patch src/brim_mtpaint/; fi
cd $S
find . \( -type f -o -type l \) -print | sort | egrep -v '/locale/'
echo "`find usr/brimbelle/share/locale -type f -print | wc -l` translations"
