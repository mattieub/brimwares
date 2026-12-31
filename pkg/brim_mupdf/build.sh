#!/bin/sh
# build.sh: build MuPDF 1.28.7 (viewer and tools for PDF, XPS, EPUB,
# CBZ, SVG...: mupdf, the X11 viewer; mutool; muraster) for brim_mupdf
# with gcc 9.5.0 (brim_gcc9) and brim_gmake, against brim_freetype,
# brim_harfbuzz, brim_libjpeg, brim_zlib and the X11 of IRIX; the other
# libraries are those of the MuPDF source (thirdparty: lcms2mt, mujs,
# openjpeg, jbig2dec, gumbo, brotli, extract, cmark-gfm), as upstream
# builds them. Install it in stage/brim_mupdf and check it (mutest.sh:
# documents drawn and their text extracted; the viewer on $DISPLAY).
# "build.sh again": go on in the tree of the last run.
set -e
V=1.28.7
D=${BRIM:-$HOME/brimbelle}
# the compilers write their temporary files in TMPDIR: keep them out of
# /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_mupdf
S=$D/stage/brim_mupdf
B=/usr/brimbelle
W=$D/build/mupdf
T=$W/mupdf-$V-source
# the output directory of the makefile: build/$(build)$(build_suffix), the
# suffix naming the tofu options (Makerules)
O=build/release-tofu-tofu_cjk_ext
# gcc of brim_gcc9; ar of the GNU binutils of brim_gcc
PATH=$B/gcc-9/bin:$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
PKG_CONFIG_PATH=$B/lib32/pkgconfig:$B/share/pkgconfig
export PKG_CONFIG_PATH

if [ "$1" = again ] && [ -d $T/$O ]; then
	cd $T
else
rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/mupdf-$V-source.tar.gz | tar xf -
cd $T
if [ -f $K/mupdf-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/mupdf-$V-irix.patch
	find . -name '*.orig' -print | xargs rm -f
fi
fi

# gcc 9: MuPDF is C99 with its exceptions in setjmp/longjmp (fz_try).
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   program (MuPDF draws with threads: muraster, mutool draw -T).
# The libraries of brimbelle for FreeType, HarfBuzz, libjpeg and zlib
#   (USE_SYSTEM_*: through pkg-config), the others from thirdparty/.
# tofu, tofu_cjk_ext (as Fedora: -DTOFU -DTOFU_CJK_EXT): only the 14
#   standard PDF fonts and DroidSansFallback (CJK) built in, not the
#   Noto fonts (other scripts, symbols, emoji) nor Charis SIL (noto.c):
#   text that a document has no font for draws as boxes.
# HAVE_GLUT=no: no mupdf-gl (no freeglut in brimbelle); HAVE_X11=yes:
#   mupdf-x11, through the x11 and xext pkg-config files of brim_x11pc.
# LDREMOVEUNREACH: --gc-sections, which ld32 has not.
# No curl (the viewer of documents on the web), no libcrypto (signatures),
#   no tesseract, no barcodes.
# -DCMS_PTR_ALIGNMENT=8, as brim_lcms2: lcms2mt (thirdparty) aligns the
#   blocks of its sub-allocator (the data of each context, doubles among
#   them) on sizeof(void *), 4 in n32, and a double of MIPS wants 8: a
#   Bus error at the first colour transform (a PDF with an ICC profile,
#   mutool draw -c gray). The macro is only read by lcms2mt.
F="-mabi=n32 -mips4 -mtune=r12000 -D_SGI_MP_SOURCE -DCMS_PTR_ALIGNMENT=8"
M="build=release verbose=yes shared=no prefix=$B libdir=$B/lib32
	CC=gcc CXX=g++ AR=$B/gcc-4.7/bin/ar XLIBS=-mabi=n32
	LDREMOVEUNREACH= USE_SYSTEM_LIBS=no USE_SYSTEM_FREETYPE=yes
	USE_SYSTEM_HARFBUZZ=yes USE_SYSTEM_LIBJPEG=yes USE_SYSTEM_ZLIB=yes
	HAVE_GLUT=no HAVE_X11=yes HAVE_LIBCRYPTO=no HAVE_CURL=no
	tofu=yes tofu_cjk_ext=yes tesseract=no barcode=no"
# (XCFLAGS has spaces: given through the environment)
XCFLAGS="$F"
export XCFLAGS
echo "make: `date +%H:%M`"
# (extra-apps: muraster, the only extra program without curl)
if gmake -k $M apps extra-apps > $W/make.log 2>&1; then :; else
	egrep 'error:|Error [0-9]|ld32: ERROR' $W/make.log | sort | uniq -c | sed 40q >&2
	tail -10 $W/make.log >&2
	exit 1
fi
echo "make done: `date +%H:%M`"
echo "warnings: `grep -c 'warning:' $W/make.log || true`"
grep 'warning:' $W/make.log | sed 's/.*warning: //' | sort | uniq -c | sort -rn | sed 15q

# install (the install of IRIX is not that of GNU, which the makefile
# calls): the programs, the static libraries and headers, the manual
# pages, the documents of MuPDF; mupdf: the X11 viewer (as Fedora)
rm -rf $S
mkdir -p $S$B/bin $S$B/lib32 $S$B/include/mupdf/fitz $S$B/include/mupdf/pdf \
	$S$B/share/man/man1 $S$B/share/doc/mupdf/examples
[ -f $O/mutool ] || { echo "build.sh: no $O/mutool" >&2; ls build >&2; exit 1; }
cp $O/mutool $O/muraster $O/mupdf-x11 $S$B/bin/
ln -s mupdf-x11 $S$B/bin/mupdf
cp $O/libmupdf.a $O/libmupdf-third.a $S$B/lib32/
cp include/mupdf/*.h $S$B/include/mupdf/
cp include/mupdf/fitz/*.h $S$B/include/mupdf/fitz/
cp include/mupdf/pdf/*.h $S$B/include/mupdf/pdf/
cp docs/man/*.1 $S$B/share/man/man1/
cp README CHANGES COPYING $S$B/share/doc/mupdf/
cp docs/examples/* $S$B/share/doc/mupdf/examples/
# the build lines in the comments of the C examples: the paths of
# brimbelle (/usr/local in the original; the libraries are in lib32, and
# the second one is libmupdf-third.a)
for f in example.c multi-threaded.c; do
	sed -e 's|/usr/local/include|/usr/brimbelle/include|' \
	    -e 's|/usr/local/share/|/usr/brimbelle/share/|' \
	    -e 's|/usr/local/lib/libmupdfthird\.a|/usr/brimbelle/lib32/libmupdf-third.a|' \
	    -e 's|/usr/local/lib/libmupdf\.a|/usr/brimbelle/lib32/libmupdf.a|' \
	    docs/examples/$f > $S$B/share/doc/mupdf/examples/$f
done
chmod 755 $S$B/bin/mutool $S$B/bin/muraster $S$B/bin/mupdf-x11
find $S$B/lib32 $S$B/include $S$B/share -type f -print | xargs chmod 644
cd $S$B
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in bin/mutool bin/muraster bin/mupdf-x11; do
	echo "$f:" `elfdump -L $f | egrep 'NEEDED|RPATH' | awk '{print $3}'`
	case "`elfdump -L $f | egrep RPATH || true`" in
	*build*|*stage*) echo "build.sh: $f: bad run path" >&2; exit 1 ;;
	esac
	ls -l $f | awk '{print "  " $5 " bytes"}'
done
for f in `find . -type f -print`; do
	# (memento.h, the memory debugger of MuPDF: a comment says where a
	# library may be put, "/usr/lib/, or in /usr/local/lib/")
	x='^$'
	case $f in ./include/mupdf/memento.h) x='or in /usr/local/lib/\. I recommend' ;; esac
	if /usr/bin/strings -a $f | egrep "/usr/(local|nekoware)|$D/" | egrep -v "$x" > $W/paths.txt; then
		echo "build.sh: $f:" >&2; sort -u $W/paths.txt | sed 5q >&2; exit 1
	fi
done
sh $D/tools/symcheck.sh $S > $W/sym.list ||
	{ echo "build.sh: symbols that no library defines:" >&2; cat $W/sym.list >&2; exit 1; }

# the icon of the IRIX desktop (mupdf.ftr, mupdf.fti of mkfti.pl) and
# its link in the Applications page of the Icon Catalog, relative as
# those of IRIX
cd $S
mkdir -p usr/lib/filetype/install/iconlib
$B/bin/perl $K/mkfti.pl usr/lib/filetype/install/iconlib/mupdf.fti
cp $K/mupdf.ftr usr/lib/filetype/install/mupdf.ftr
chmod 644 usr/lib/filetype/install/mupdf.ftr usr/lib/filetype/install/iconlib/mupdf.fti
mkdir -p usr/lib/desktop/iconcatalog/pages/C/Applications
ln -s ../../../../../../brimbelle/bin/mupdf \
	usr/lib/desktop/iconcatalog/pages/C/Applications/MuPDF
[ -x $S$B/bin/mupdf ] || { echo "build.sh: no bin/mupdf for the Icon Catalog" >&2; exit 1; }
# the rule compiled by fftr, as the exit operation (make -u in
# /usr/lib/filetype) will: no error, no warning
R=$W/ftr
rm -rf $R
mkdir -p $R/install/iconlib $R/iconlib
cp /usr/lib/filetype/iconlib/generic.exec.open.fti /usr/lib/filetype/iconlib/generic.exec.closed.fti $R/iconlib/
cp $K/mupdf.ftr $R/install/
cp usr/lib/filetype/install/iconlib/mupdf.fti $R/install/iconlib/
if (cd $R/install && /usr/sbin/fftr mupdf.ftr -o ../mupdf.otr) > $W/fftr.out 2>&1; then :; else
	echo "build.sh: fftr:" >&2; cat $W/fftr.out >&2; exit 1
fi
if [ -s $W/fftr.out ]; then
	echo "build.sh: fftr:" >&2; cat $W/fftr.out >&2; exit 1
fi
echo "fftr: mupdf.ftr ok (`egrep -c vertex usr/lib/filetype/install/iconlib/mupdf.fti` vertices in the badge)"
cd $S$B

# the tests: mutest.sh on the stage
sh $K/mutest.sh $S$B/bin

mkdir -p src/brim_mupdf
cp $D/dl/mupdf-$V-source.tar.gz $K/mutest.sh $K/mkfti.pl $K/mupdf.ftr src/brim_mupdf/
if [ -f $K/mupdf-$V-irix.patch ]; then cp $K/mupdf-$V-irix.patch src/brim_mupdf/; fi
cd $S
find . \( -type f -o -type l \) -print | sort | egrep -v '/include/'
echo "`find . -type f -print | egrep -c '/include/' || true` headers"
