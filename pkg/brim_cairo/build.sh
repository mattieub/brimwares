#!/bin/sh
# build.sh: build cairo 1.18.6 for brim_cairo with Meson (brim_meson),
# samu (brim_samurai) and gcc 4.7.4 (brim_gcc): Meson does not know
# MIPSpro. Install it in stage/brim_cairo, check it, then run its tests.
set -e
V=1.18.6
D=${BRIM:-$HOME/brimbelle}
# the compilers and the tests write their temporary files in TMPDIR:
# keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_cairo
S=$D/stage/brim_cairo
B=/usr/brimbelle
W=$D/build/cairo
PATH=$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
# pixman from its stage while brim_pixman is not installed
OVERLAY="brim_pixman"
. $D/tools/overlay.sh

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/cairo-$V.tar.xz | tar xf -
cd cairo-$V
# The IRIX patch, for the tests and the tools only (the library is that
# of upstream):
# - meson.build, perf, util: basename () is in libgen on IRIX; the
#   programs of test, perf and util that call it are linked with it.
# - test/meson.build links the source directory of the tests into the
#   build one with "ln -sfn"; the ln of IRIX has no -n (not needed: the
#   build directory is new). Meson calls IRIX "irix64".
# - test/pdf-tagged-text.c: a memmem() for IRIX, which has none.
# - test/cairo-test-trace.c (a tool to replay traces, not run by the
#   tests): a mkdtemp() for IRIX, from mktemp() and mkdir().
patch -p1 -s < $K/cairo-$V-irix.patch
if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (cairo is thread-safe: the errno of the thread).
# -Doptimization=2: the release buildtype would be -O3.
# The backends: image, Xlib with the RENDER library (brim_libxrender;
#   the X server of IRIX has no RENDER, cairo draws with pixman then and
#   sends the images, by MIT-SHM), PNG, PDF, PS, SVG and script (zlib),
#   FreeType and fontconfig fonts; cairo-gobject (glib). No xcb (the X
#   libraries of IRIX are those of X11R6.6), Quartz nor DirectWrite.
# -Dtests=auto: the test suite is built (it needs PNG only); gs,
#   poppler and librsvg, with which it would check the PS, PDF and SVG
#   output, are not in brimbelle (yet).
F="-mabi=n32 -mips4 -mtune=r12000 -D_SGI_MP_SOURCE"
CC=gcc CFLAGS="$F" LDFLAGS="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
meson setup --prefix=$B --libdir=lib32 --wrap-mode=nodownload \
	-Doptimization=2 -Ddebug=false -Db_colorout=never -Ddefault_library=both \
	-Dpng=enabled -Dzlib=enabled -Dfreetype=enabled -Dfontconfig=enabled \
	-Dxlib=enabled -Dxcb=disabled -Dxlib-xcb=disabled -Dglib=enabled \
	-Dquartz=disabled -Ddwrite=disabled -Dlzo=disabled -Dspectre=disabled \
	-Dsymbol-lookup=disabled -Dgtk2-utils=disabled -Dgtk_doc=false \
	-Dtests=auto \
	_build > $W/setup.log 2>&1 || { tail -30 $W/setup.log >&2; exit 1; }
egrep "Run-time dependency|Atomic ops|IPC_RMID|Checking for function \"(shm_open|ctime_r|mmap|fork|waitpid|alarm|posix_fadvise)\"" $W/setup.log || true
sed -n '/^  Surface Backends/,/^  Subprojects/p' $W/setup.log
meson compile -C _build > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `grep -c 'warning:' $W/make.log`"

rm -rf $S
meson install -C _build --destdir $S > $W/install.log 2>&1 ||
	{ tail -30 $W/install.log >&2; exit 1; }
cd $S$B
file lib32/libcairo*.so.*.*
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in lib32/lib*.so.*.* `ls bin/* 2>/dev/null || true`; do
	case "`file $f`" in *ELF*) ;; *) continue ;; esac
	echo "$f:" `elfdump -L $f | egrep 'SONAME|NEEDED|RPATH' | awk '{print $3}'`
	case "`elfdump -L $f | egrep RPATH || true`" in
	*build*|*stage*|*overlay*) echo "build.sh: $f: bad run path" >&2; exit 1 ;;
	esac
done
# no path of /usr/local, Nekoware, the build or the overlay in the files
for f in `find . -type f -print`; do
	# (/usr/bin/strings, that of IRIX: the strings of the data of a
	# binary. meson install shortens the run path of the build in place
	# in .dynstr, where the rest of it stays, referenced by no entry;
	# the run path itself is checked above. ld32 records its command
	# line, -L paths included, in each binary: not a dependency, mkdist
	# skips it too)
	if /usr/bin/strings $f | egrep -v "^ld32::" | egrep "/usr/(local|nekoware)|$D/" > $W/paths.txt; then
		echo "build.sh: $f:" >&2; sort -u $W/paths.txt | sed 5q >&2; exit 1
	fi
done
for f in lib32/pkgconfig/*.pc; do
	echo "$f: `sed -n 's/^Requires: //p;s/^Requires.private: /private: /p' $f | tr '\n' ' '`"
done

# the ABI between MIPSpro and gcc: a program built by MIPSpro on the
# staged library built by gcc (doubles by value, matrices, the toy text
# API with FreeType and fontconfig, PNG out and in), and the Xlib
# surface on a pixmap of the X server when DISPLAY is set (no window):
# cairo draws with pixman there (no RENDER) and puts the image
cat > $W/abi.c <<'EOC'
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <cairo.h>
#include <cairo-xlib.h>
#include <X11/Xutil.h>

static unsigned
pixel (cairo_surface_t *s, int x, int y)
{
	unsigned char *d = cairo_image_surface_get_data (s);

	cairo_surface_flush (s);
	return *(unsigned *) (d + y * cairo_image_surface_get_stride (s) + 4 * x);
}

static void
draw (cairo_t *cr)
{
	cairo_set_source_rgb (cr, 1, 1, 1);
	cairo_paint (cr);
	cairo_set_source_rgba (cr, 1, 0, 0, 1);
	cairo_rectangle (cr, 10.5, 10.5, 20, 20);
	cairo_fill (cr);
	cairo_set_source_rgb (cr, 0, 0, 1);
	cairo_arc (cr, 70, 20, 10, 0, 2 * 3.14159265358979);
	cairo_fill (cr);
	cairo_select_font_face (cr, "sans-serif", CAIRO_FONT_SLANT_NORMAL, CAIRO_FONT_WEIGHT_BOLD);
	cairo_set_font_size (cr, 20);
	cairo_move_to (cr, 5, 55);
	cairo_set_source_rgb (cr, 0, 0, 0);
	cairo_show_text (cr, "IRIX");
}

int
main (int argc, char **argv)
{
	cairo_surface_t *s, *p;
	cairo_t *cr;
	cairo_matrix_t m;
	double x = 1, y = 2;
	int i, dark = 0, bad = 0;

	s = cairo_image_surface_create (CAIRO_FORMAT_RGB24, 100, 60);
	cr = cairo_create (s);
	draw (cr);
	cairo_matrix_init_scale (&m, 2.0, 3.0);
	cairo_matrix_translate (&m, 0.5, 0.25);
	cairo_matrix_transform_point (&m, &x, &y);
	if (x != 3.0 || y != 6.75)
		bad |= 1;
	cairo_destroy (cr);
	if ((pixel (s, 20, 20) & 0xffffff) != 0xff0000 ||
	    (pixel (s, 70, 20) & 0xffffff) != 0x0000ff ||
	    (pixel (s, 95, 5) & 0xffffff) != 0xffffff)
		bad |= 2;
	for (i = 0; i < 100 * 25; i++)
		if ((pixel (s, i % 100, 35 + i / 100) & 0xff) < 0x40)
			dark++;
	if (dark < 50)
		bad |= 4;
	printf ("image: rect %06x, circle %06x, %d dark pixels of text\n",
		pixel (s, 20, 20) & 0xffffff, pixel (s, 70, 20) & 0xffffff, dark);
	if (cairo_surface_write_to_png (s, argv[1]) != CAIRO_STATUS_SUCCESS)
		bad |= 8;
	p = cairo_image_surface_create_from_png (argv[1]);
	if (cairo_surface_status (p) != CAIRO_STATUS_SUCCESS ||
	    (pixel (p, 20, 20) & 0xffffff) != 0xff0000)
		bad |= 16;
	cairo_surface_destroy (p);
	if (getenv ("DISPLAY") != NULL) {
		Display *dpy = XOpenDisplay (NULL);
		int scr = DefaultScreen (dpy);
		Pixmap pm = XCreatePixmap (dpy, RootWindow (dpy, scr), 100, 60, DefaultDepth (dpy, scr));
		cairo_surface_t *xs = cairo_xlib_surface_create (dpy, pm, DefaultVisual (dpy, scr), 100, 60);
		XImage *im;

		cr = cairo_create (xs);
		draw (cr);
		cairo_destroy (cr);
		cairo_surface_flush (xs);
		Visual *v = DefaultVisual (dpy, scr);
		unsigned long rgb = v->red_mask | v->green_mask | v->blue_mask, r, c;

		im = XGetImage (dpy, pm, 0, 0, 100, 60, AllPlanes, ZPixmap);
		r = XGetPixel (im, 20, 20) & rgb;
		c = XGetPixel (im, 70, 20) & rgb;
		/* the masks of the visual: red may be the low byte (BGR) */
		printf ("xlib: rect %06lx, circle %06lx (red mask %06lx, blue mask %06lx)\n",
			r, c, v->red_mask, v->blue_mask);
		if (r != v->red_mask || c != v->blue_mask)
			bad |= 32;
		XDestroyImage (im);
		cairo_surface_destroy (xs);
		XFreePixmap (dpy, pm);
		XCloseDisplay (dpy);
	}
	cairo_surface_destroy (s);
	printf ("cairo %s: %s\n", cairo_version_string (), bad ? "FAILED" : "ok");
	return bad;
}
EOC
c99 -n32 -mips4 -O2 -I$S$B/include/cairo -I$OV/include/pixman-1 -I$B/include/freetype2 \
	-I$B/include -o $W/abi $W/abi.c -L$S$B/lib32 -L$OV/lib32 -L$B/lib32 \
	-lcairo -lX11 -rpath $B/lib32
_RLDN32_ROOT=$S:/ $W/abi $W/abi.png || { echo "build.sh: the ABI test failed" >&2; exit 1; }

# the tests: the test suite of cairo (cairo-test-suite, one program, a
# fork for each test, compared with the reference images of the
# archive), on the image backends only (CAIRO_TEST_TARGET=image: argb32
# and rgb24). Its failures are counted and listed (the suite has failures
# on every system: the reference images were made with other versions of
# FreeType and pixman), not taken as an error. CAIRO_TEST_TIMEOUT: 600 s
# for a test rather than 60 (the Octane is slow).
cd $W/cairo-$V/_build/test
srcdir=../../test CAIRO_TEST_TARGET=image CAIRO_TEST_TIMEOUT=600 \
	./cairo-test-suite > $W/check.log 2>&1 || true
egrep "Passed|Failed|Crashed|Expected|Untested|XFAIL|Skipped" $W/check.log | tail -8 || true
# the failures of each format, and those that the CI of cairo does not
# list (.gitlab-ci/ignore-image-*.txt: its failures on Linux). The lines
# of cairo-test-suite end with a CR before the result.
for f in argb32 rgb24; do
	tr '\r' '\n' < $W/check.log | egrep "\.image\.$f \[[0-9x]*\]:[	 ]*FAIL\$" |
		sed "s/\.image\.$f .*//;s/.*[	 ]//" | sort -u > $W/check-failed-$f.txt || true
	tr -d '\r' < $W/cairo-$V/.gitlab-ci/ignore-image-$f.txt | sed 's/[	 ]*$//' |
		egrep -v '^#|^$' | sort -u > $W/ci-$f.txt
	echo "image $f: `wc -l < $W/check-failed-$f.txt | tr -d ' '` failed;" \
		"not in the CI list of cairo:" `comm -23 $W/check-failed-$f.txt $W/ci-$f.txt`
done

cd $S$B
mkdir -p src/brim_cairo
cp $D/dl/cairo-$V.tar.xz $K/cairo-$V-irix.patch src/brim_cairo/
find . \( -type f -o -type l \) -print | sort | egrep -v '/include/'
echo "`find include -type f -print | wc -l` headers"
