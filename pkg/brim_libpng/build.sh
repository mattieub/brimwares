#!/bin/sh
# build.sh: build libpng 1.6.59 for brim_libpng with MIPSpro, brim_bash
# and brim_gmake, against brim_zlib, and install it in stage/brim_libpng.
# CHECK=1 also runs the test suite (results in build/libpng/check.log).
set -e
V=1.6.59
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libpng
S=$D/stage/brim_libpng
B=/usr/brimbelle
W=$D/build/libpng
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/libpng-$V.tar.gz | tar xf -
cd libpng-$V
# scripts/*.awk: the IRIX nawk sets the variables of the command line
# (out=file...) before BEGIN, whose defaults overwrote them: configure
# found awk broken. The defaults are now set only if empty.
patch -p1 -s < $K/libpng-$V-irix.patch
find . -name '*.orig' -print | xargs rm -f

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (any program may load it with libpthread).
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# zlib: brim_zlib (/usr/brimbelle/lib32, with an rpath), not the zlib of
#   IRIX (/usr/lib32/libz.so, much older). -Wl,-rpath: libtool takes a
#   bare -rpath for its own option and leaves it out of the link of
#   libpng16.so, which then had no RPATH to find libz.so.1.
# No MIPS MSA nor MMI code (configure enables them only on mipsel).
# ac_cv_c_restrict=no: config.h defines restrict as empty, for the build
#   of libpng only (png_structrp and png_inforp are restrict pointers in
#   it; the installed pngconf.h has no restrict for MIPSpro anyway).
#   MIPSpro -O2 drops a structure assignment through a restrict pointer
#   when it is the last store of the function and the structure comes
#   from function results (brimbelle tools/mipspro, bug 6): the cHRM
#   chromaticities were never stored in png_struct (png_handle_cHRM),
#   and rgb_to_gray used the default coefficients (pngvalid-transform).
CC="c99 -n32" CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196" \
CPPFLAGS="-I$B/include" LDFLAGS="-L$B/lib32 -Wl,-rpath,$B/lib32" \
ac_cv_c_restrict=no \
bash ./configure --prefix=$B --libdir=$B/lib32 \
	--disable-dependency-tracking --enable-shared --enable-static \
	--with-zlib-prefix=$B
if egrep '^#define restrict /\*\*/' config.h > /dev/null; then :; else
	echo "build.sh: restrict is not empty in config.h:" >&2
	egrep 'define restrict' config.h >&2; exit 1
fi
gmake

if [ -n "$CHECK" ]; then
	if gmake check > $W/check.log 2>&1; then r=PASS; else r=FAIL; fi
	echo "$r: gmake check" | tee -a $W/check.log
	egrep '^# (TOTAL|PASS|SKIP|XFAIL|FAIL|XPASS|ERROR)|^(FAIL|ERROR|XPASS):' \
		$W/check.log || true
fi

rm -rf $S
gmake install DESTDIR=$S
# pngfix links with libpng: libtool cannot relink programs against
# libraries in DESTDIR on IRIX, and may install its wrapper script. Link
# it by hand against the staged library, with /usr/brimbelle/lib32 as the
# only rpath (png-fix-itxt links with zlib only).
for p in pngfix png-fix-itxt; do
	if sed 1q $S$B/bin/$p | egrep '^#!' > /dev/null; then
		echo "build.sh: $p: libtool wrapper, linked again"
		o=`ls contrib/tools/$p.o contrib/tools/*-$p.o 2>/dev/null | sed 1q`
		if [ -z "$o" ]; then echo "build.sh: no object for $p" >&2; exit 1; fi
		c99 -n32 -mips4 -TARG:proc=r12000 -O2 -o $S$B/bin/$p $o \
			-L$S$B/lib32 -lpng16 -L$B/lib32 -lz -lm -rpath $B/lib32
	fi
done
cd $S$B
rm -f lib32/*.la
rm -rf share/doc
/usr/bin/strip bin/pngfix bin/png-fix-itxt
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi

# the staged library, from a program built like a user's: read pngtest.png
# (91x69) to RGBA, write it, read it again and compare
cat > $W/rt.c <<'EOC'
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <png.h>
#include <zlib.h>
static int rd (char const *f, png_image *im, png_bytep *buf)
{
	memset (im, 0, sizeof *im);
	im->version = PNG_IMAGE_VERSION;
	if (! png_image_begin_read_from_file (im, f))
		return fprintf (stderr, "%s: %s\n", f, im->message), 0;
	im->format = PNG_FORMAT_RGBA;
	*buf = malloc (PNG_IMAGE_SIZE (*im));
	if (*buf == NULL || ! png_image_finish_read (im, NULL, *buf, 0, NULL))
		return fprintf (stderr, "%s: %s\n", f, im->message), 0;
	return 1;
}
int main (int argc, char **argv)
{
	png_image a, b;
	png_bytep pa, pb;
	if (argc != 3 || ! rd (argv[1], &a, &pa))
		return 1;
	if (! png_image_write_to_file (&a, argv[2], 0, pa, 0, NULL))
		return fprintf (stderr, "%s: %s\n", argv[2], a.message), 1;
	if (! rd (argv[2], &b, &pb))
		return 1;
	if (a.width != b.width || a.height != b.height
	    || memcmp (pa, pb, PNG_IMAGE_SIZE (a)) != 0)
		return fprintf (stderr, "round trip differs\n"), 1;
	printf ("libpng %s, zlib %s: %lux%lu, round trip ok\n",
		png_get_libpng_ver (NULL), zlibVersion (),
		(unsigned long) a.width, (unsigned long) a.height);
	return 0;
}
EOC
c99 -n32 -mips4 -O2 -diag_error 1196 -I$S$B/include -I$B/include -o $W/rt $W/rt.c \
	-L$S$B/lib32 -lpng -L$B/lib32 -lz -rpath $B/lib32
(
LD_LIBRARYN32_PATH=$S$B/lib32
export LD_LIBRARYN32_PATH
if $W/rt $W/libpng-$V/pngtest.png $W/rt.png > $W/rt.out 2>&1; then :; else
	echo "build.sh: round trip:" >&2; cat $W/rt.out >&2; exit 1
fi
cat $W/rt.out
if egrep ": 91x69, round trip ok" $W/rt.out > /dev/null; then :; else
	echo "build.sh: wrong size" >&2; exit 1
fi
if bin/pngfix $W/rt.png > $W/fix.out 2>&1; then :; else
	echo "build.sh: pngfix rt.png:" >&2; cat $W/fix.out >&2; exit 1
fi
)	# no "|| exit 1": it would turn off set -e in the subshell
for f in bin/pngfix lib32/libpng16.so.*.*; do
	echo "== $f"; elfdump -L $f | egrep 'SONAME|RPATH|NEEDED'
	if elfdump -L $f | egrep "RPATH.*$B/lib32" > /dev/null; then :; else
		echo "build.sh: $f: no RPATH $B/lib32 (libz.so.1)" >&2; exit 1
	fi
done
mkdir -p src/brim_libpng
cp $D/dl/libpng-$V.tar.gz $K/libpng-$V-irix.patch src/brim_libpng/
