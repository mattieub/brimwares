#!/bin/sh
# build.sh: build libtiff 4.7.2 for brim_libtiff with MIPSpro, brim_bash
# and brim_gmake, against brim_zlib, brim_libjpeg and brim_xz, and install
# it in stage/brim_libtiff.
# CHECK=1 also runs the test suite (results in build/tiff/check.log).
set -e
V=4.7.2
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) and the tests write their temporary
# files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libtiff
S=$D/stage/brim_libtiff
B=/usr/brimbelle
W=$D/build/tiff
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
F="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196"

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/tiff-$V.tar.gz | tar xf -
cd tiff-$V
# The IRIX patch: libtiff/tif_lzma.c tests "#if LZMA_VERSION >= ...", and
# LZMA_VERSION (lzma/version.h) is made with UINT32_C(), which the
# stdint.h of IRIX defines as a cast, (uint_least32_t)(x): the
# preprocessor cannot evaluate it (cc-1059, "a function call is not
# allowed in a constant expression"). LZMA_VERSION_MAJOR and _MINOR
# instead.
/usr/sbin/patch -p1 -s < $K/tiff-$V-irix.patch
find . -name "*.orig" -print | xargs rm -f

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (any program may load it with libpthread).
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# -OPT:IEEE_NaN_inf=ON: comparisons with NaN and infinity as IEEE 754
#   says (MIPSpro does not by default); the LogLuv and floating-point
#   predictor code meets them in any file.
# -Wl,-rpath: libtool takes a bare -rpath for its own option; libtiff
#   needs the RPATH /usr/brimbelle/lib32 for libz, libjpeg and liblzma.
# --disable-ld-version-script: the ld of IRIX has no GNU version scripts.
# --disable-cxx: no libtiffxx (the C++ streams interface; the CC of
#   MIPSpro predates the C++ of the C++ compilers of brimbelle, and
#   nothing of brimbelle needs it).
# --disable-opengl, --without-x: no tiffgt (it needs GLUT).
# libdeflate, JBIG-KIT, LERC, zstd and WebP are not in brimbelle: their
#   codecs are turned off, not left to what configure finds.
# --disable-sphinx: the man pages are the prebuilt ones of the archive.
# --disable-contrib: the contrib programs are not installed anyway.
CC="c99 -n32" CFLAGS="$F" CPPFLAGS="-I$B/include" \
LDFLAGS="-L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 \
	--disable-dependency-tracking --enable-shared --enable-static \
	--disable-ld-version-script --disable-cxx --disable-opengl --without-x \
	--disable-libdeflate --disable-jbig --disable-lerc --disable-zstd \
	--disable-webp --disable-sphinx --disable-contrib \
	--with-zlib-include-dir=$B/include --with-zlib-lib-dir=$B/lib32 \
	--with-jpeg-include-dir=$B/include --with-jpeg-lib-dir=$B/lib32 \
	--with-lzma-include-dir=$B/include --with-lzma-lib-dir=$B/lib32 \
	> $W/configure.out 2>&1 || { tail -30 $W/configure.out >&2; exit 1; }
sed -n '/Support for external codecs/,/OpenGL support/p' $W/configure.out
# (the codecs are defined in tiffconf.h, LZMA in tif_config.h)
for c in ZIP_SUPPORT JPEG_SUPPORT OJPEG_SUPPORT LZMA_SUPPORT PIXARLOG_SUPPORT; do
	cat libtiff/tiffconf.h libtiff/tif_config.h | egrep "^#define $c 1" > /dev/null ||
		{ echo "build.sh: no $c" >&2; exit 1; }
done
egrep '^#define HOST_BIGENDIAN 1' libtiff/tiffconf.h > /dev/null ||
	{ echo "build.sh: not big-endian" >&2; exit 1; }
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`"
egrep 'cc-[0-9]+ c99: WARNING' $W/make.log | sed 's/.*\(cc-[0-9]*\).*/\1/' | sort | uniq -c || true

if [ -n "$CHECK" ]; then
	# the test scripts are #!/bin/sh: run them with bash, as configure
	# was (the sh of IRIX takes $( ) only with _XPG=1)
	if gmake check SHELL=$B/bin/bash > $W/check.log 2>&1; then r=PASS; else r=FAIL; fi
	echo "$r: gmake check" | tee -a $W/check.log
	egrep '^(# )?(TOTAL|PASS|SKIP|XFAIL|FAIL|XPASS|ERROR):' $W/check.log | sort | uniq -c || true
	egrep '^(FAIL|ERROR|XPASS):' $W/check.log | sort | uniq -c || true
fi

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -30 $W/install.log >&2; exit 1; }
cd $S$B
# libtool cannot relink programs against libraries in DESTDIR on IRIX
# (inherit_rpath): it installed its wrapper scripts. Each wrapper holds
# the relink command, with /usr/brimbelle/lib32 as the only run path; run
# it against the staged library (as brim_flac does).
for f in bin/*; do
	grep "temporary wrapper script for" $f > /dev/null || continue
	relink_command=
	eval "`sed -n '/^relink_command=/p' $f`"
	if [ -z "$relink_command" ]; then echo "build.sh: $f: no relink command" >&2; exit 1; fi
	relink_command=`echo "$relink_command" | sed "s|@OUTPUT@|$S$B/$f.new|; s| -L$B/lib32 | -L$S$B/lib32 -L$B/lib32 |"`
	eval "$relink_command" > /dev/null
	mv $f.new $f
	chmod 755 $f
	echo "build.sh: $f linked again"
done
rm -f lib32/*.la
rm -rf share/doc
# the prebuilt man pages of three programs that are not installed:
# rgb2ycbcr and thumbnail (no longer built by libtiff), tiffgt (OpenGL)
rm -f share/man/man1/rgb2ycbcr.1 share/man/man1/thumbnail.1 share/man/man1/tiffgt.1
chmod 755 lib32/lib*.so.*
for f in bin/*; do
	case "`file $f`" in *ELF*) /usr/bin/strip $f ;; esac
done
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
echo "programs: `ls bin | tr '\n' ' '`"

# the staged programs and library: an RGB image (gradients and noise),
# written uncompressed by ppm2tiff, copied by tiffcp to every lossless
# codec (LZW, Deflate, PackBits, LZMA, with and without the horizontal
# predictor), then back uncompressed: tiffcmp finds the same pixels; to
# JPEG (lossy): tiffinfo reads it and tiff2rgba decodes it
(
# rld searches the RPATH (/usr/brimbelle/lib32) before
# LD_LIBRARYN32_PATH: the stage goes first in the root path of rld
# instead, or an installed library would be the one tested
_RLDN32_ROOT=$S:/
export _RLDN32_ROOT
cd $W
perl -e '
	$w = 301; $h = 203;
	open F, ">t.ppm" or die; binmode F;
	print F "P6\n$w $h\n255\n";
	srand (1);
	for $y (0 .. $h - 1) {
		for $x (0 .. $w - 1) {
			print F pack ("C3", ($x * 255 / ($w - 1)) & 255,
				($y * 255 / ($h - 1)) & 255, int (rand (256)));
		}
	}
	close F;'
P=$S$B/bin
$P/ppm2tiff -c none t.ppm t.tif
for c in lzw lzw:2 zip zip:2 packbits lzma lzma:2; do
	rm -f c.tif back.tif
	$P/tiffcp -c $c t.tif c.tif
	$P/tiffcp -c none c.tif back.tif
	$P/tiffcmp t.tif back.tif ||
		{ echo "build.sh: tiffcp -c $c: pixels differ" >&2; exit 1; }
	echo "tiffcp -c $c: `ls -l c.tif | awk '{ print $5 }'` bytes, same pixels back"
done
rm -f c.tif rgba.tif
# (JPEG in TIFF wants strips of a multiple of 16 rows)
$P/tiffcp -c jpeg:75 -r 16 t.tif c.tif
$P/tiffinfo c.tif | egrep 'Compression Scheme|Image Width'
$P/tiff2rgba c.tif rgba.tif
$P/tiffinfo rgba.tif | egrep 'Image Width' > /dev/null ||
	{ echo "build.sh: tiff2rgba of the JPEG file" >&2; exit 1; }
echo "tiffcp -c jpeg:75: `ls -l c.tif | awk '{ print $5 }'` bytes, decoded by tiff2rgba"
)	# no "|| exit 1": it would turn off set -e in the subshell
for f in bin/tiffinfo lib32/libtiff.so.*.*; do
	echo "== $f"; elfdump -L $f | egrep 'SONAME|RPATH|NEEDED'
	if elfdump -L $f | egrep "RPATH.*($D|build/|stage/)" > /dev/null; then
		echo "build.sh: $f: RPATH into the build tree" >&2; exit 1
	fi
	if elfdump -L $f | egrep "RPATH.*$B/lib32" > /dev/null; then :; else
		echo "build.sh: $f: no RPATH $B/lib32" >&2; exit 1
	fi
done
mkdir -p src/brim_libtiff
cp $D/dl/tiff-$V.tar.gz $K/tiff-$V-irix.patch src/brim_libtiff/
