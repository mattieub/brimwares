#!/bin/sh
# build.sh: build pixman 0.46.4 for brim_pixman with Meson (brim_meson),
# samu (brim_samurai) and gcc 4.7.4 (brim_gcc): Meson does not know
# MIPSpro. Install it in stage/brim_pixman, check it, then run its tests.
set -e
V=0.46.4
D=${BRIM:-$HOME/brimbelle}
# the compilers and the tests write their temporary files in TMPDIR:
# keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_pixman
S=$D/stage/brim_pixman
B=/usr/brimbelle
W=$D/build/pixman
PATH=$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/pixman-$V.tar.xz | tar xf -
cd pixman-$V
# The IRIX patch:
# - pixman/pixman-access.c: the pixels of PIXMAN_a16b16g16r16 (64 bits)
#   were read and written with loads and stores of 64 bits, but the rows
#   of an image are only aligned on 4 bytes: a bus error on MIPS
#   (stress-test). They are two words of 32 bits now.
# - test/utils/utils.c (a test helper): the fenced buffers of the tests
#   (protected pages around them, to catch the accesses out of bounds)
#   were mapped with MAP_ANONYMOUS or MAP_ANON, which IRIX has not; a
#   private mapping of /dev/zero is anonymous memory there.
patch -p1 -s < $K/pixman-$V-irix.patch
if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library.
# -Doptimization=2: the release buildtype would be -O3.
# -Dauto_features=disabled: no SIMD path is for the R10000/R12000 (the
#   MIPS ones are DSPr2 and Loongson MMI), no OpenMP, GTK nor libpng for
#   the tests and demos; then the tests on.
# -Dtls=disabled: the thread-local caches of pixman by pthread keys
#   (pthread_once, pthread_getspecific) rather than __thread, which gcc
#   emulates on IRIX with the same calls (emutls of libgcc).
F="-mabi=n32 -mips4 -mtune=r12000 -D_SGI_MP_SOURCE"
CC=gcc CFLAGS="$F" LDFLAGS="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
meson setup --prefix=$B --libdir=lib32 --wrap-mode=nodownload \
	-Doptimization=2 -Ddebug=false -Db_colorout=never -Ddefault_library=both \
	-Dauto_features=disabled -Dtests=enabled -Dtls=disabled \
	_build > $W/setup.log 2>&1 || { tail -30 $W/setup.log >&2; exit 1; }
egrep "Host machine cpu|Checking (if|for)|Run-time dependency|Has header" $W/setup.log || true
meson compile -C _build > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `grep -c 'warning:' $W/make.log`"

rm -rf $S
meson install -C _build --destdir $S > $W/install.log 2>&1 ||
	{ tail -30 $W/install.log >&2; exit 1; }
cd $S$B
file lib32/libpixman-1.so.*.*
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in lib32/libpixman-1.so.*.*; do
	echo "$f:" `elfdump -L $f | egrep 'SONAME|NEEDED|RPATH' | awk '{print $3}'`
	case "`elfdump -L $f | egrep RPATH || true`" in
	*build*|*stage*) echo "build.sh: $f: bad run path" >&2; exit 1 ;;
	esac
done
if strings lib32/libpixman-1.so.*.* | egrep '/usr/(local|nekoware)'; then
	echo "build.sh: /usr/local or /usr/nekoware in libpixman" >&2; exit 1
fi
sed -n '/^Libs/p;/^Cflags/p;/^Requires/p' lib32/pkgconfig/pixman-1.pc

# the ABI between MIPSpro and gcc: a program built by MIPSpro on the
# staged library built by gcc (structures by pointer, 16.16 fixed point,
# doubles of pixman_f_transform, varargs-free API), compositing OVER a
# translucent solid on an a8r8g8b8 image, scaling it by 2 with a
# bilinear filter, and a region
cat > $W/abi.c <<'EOC'
#include <stdio.h>
#include <stdint.h>
#include <pixman.h>

int
main (void)
{
	static uint32_t src[4 * 4], dst[8 * 8];
	pixman_color_t c = { 0xffff, 0x0000, 0x0000, 0x8080 };
	pixman_image_t *s, *d, *fill;
	pixman_f_transform_t ft;
	pixman_transform_t t;
	pixman_region32_t r;
	int i, bad = 0;

	for (i = 0; i < 16; i++)
		src[i] = 0xff0000ff;	/* opaque blue */
	for (i = 0; i < 64; i++)
		dst[i] = 0xffffffff;	/* opaque white */
	s = pixman_image_create_bits (PIXMAN_a8r8g8b8, 4, 4, src, 16);
	d = pixman_image_create_bits (PIXMAN_a8r8g8b8, 8, 8, dst, 32);
	fill = pixman_image_create_solid_fill (&c);
	pixman_image_composite32 (PIXMAN_OP_OVER, fill, NULL, d, 0, 0, 0, 0, 0, 0, 1, 1);
	printf ("over: %08x\n", dst[0]);
	/* red 0xff, half of the white left in green and blue */
	if ((dst[0] >> 16) != 0xffff || (dst[0] >> 8 & 0xff) != (dst[0] & 0xff) ||
	    (dst[0] & 0xff) < 0x7e || (dst[0] & 0xff) > 0x80)
		bad |= 1;
	pixman_f_transform_init_scale (&ft, 0.5, 0.5);
	if (!pixman_transform_from_pixman_f_transform (&t, &ft) ||
	    t.matrix[0][0] != pixman_double_to_fixed (0.5))
		bad |= 2;
	pixman_image_set_transform (s, &t);
	pixman_image_set_filter (s, PIXMAN_FILTER_BILINEAR, NULL, 0);
	pixman_image_composite32 (PIXMAN_OP_SRC, s, NULL, d, 0, 0, 0, 0, 0, 0, 8, 8);
	printf ("scaled: %08x %08x\n", dst[2 * 8 + 2], dst[7 * 8 + 7]);
	if (dst[2 * 8 + 2] != 0xff0000ff)
		bad |= 4;
	pixman_region32_init_rect (&r, 0, 0, 10, 10);
	pixman_region32_union_rect (&r, &r, 5, 5, 10, 10);
	printf ("region: %d rectangles, extents %d,%d-%d,%d\n",
		pixman_region32_n_rects (&r), r.extents.x1, r.extents.y1,
		r.extents.x2, r.extents.y2);
	if (pixman_region32_n_rects (&r) != 3 || r.extents.x2 != 15)
		bad |= 8;
	pixman_region32_fini (&r);
	pixman_image_unref (fill);
	pixman_image_unref (s);
	pixman_image_unref (d);
	printf ("pixman %s: %s\n", pixman_version_string (), bad ? "FAILED" : "ok");
	return bad;
}
EOC
c99 -n32 -mips4 -O2 -I$S$B/include/pixman-1 -o $W/abi $W/abi.c \
	-L$S$B/lib32 -L$B/lib32 -lpixman-1 -rpath $B/lib32
_RLDN32_ROOT=$S:/ $W/abi || { echo "build.sh: the ABI test failed" >&2; exit 1; }

# the tests, one at a time (one processor), with 30 times the timeout
# of the project (120 s for each test: the Octane is slow, without SIMD
# nor OpenMP)
cd $W/pixman-$V
meson test -C _build --num-processes 1 --timeout-multiplier 30 > $W/check.log 2>&1 || true
cp _build/meson-logs/testlog.txt $W/testlog.txt
egrep "^(Ok|Expected Fail|Fail|Unexpected Pass|Skipped|Timeout):" $W/check.log || true
bad=`egrep "^ *[0-9]+/[0-9]+ .* (FAIL|TIMEOUT|ERROR)" $W/check.log || true`
if [ -n "$bad" ]; then echo "build.sh: tests failed:" >&2; echo "$bad" >&2; exit 1; fi

cd $S$B
mkdir -p src/brim_pixman
cp $D/dl/pixman-$V.tar.xz $K/pixman-$V-irix.patch src/brim_pixman/
find . \( -type f -o -type l \) -print | sort | egrep -v '/include/'
echo "`find include -type f -print | wc -l` headers"
