#!/bin/sh
# build.sh: build librsvg 2.40.21 (the last librsvg in C: the SVG
# renderer of GNOME, its gdk-pixbuf loader, rsvg-convert and the GTK 3
# viewer rsvg-view-3) for brim_librsvg with MIPSpro 7.4.4m (c99) and
# brim_gmake, against brim_libcroco, brim_libxml2, brim_cairo,
# brim_pango, brim_gdk_pixbuf, brim_glib and brim_gtk3. Run its tests,
# install it in stage/brim_librsvg and check it; the ABI test is built by
# gcc.
set -e
V=2.40.21
D=${BRIM:-$HOME/brimbelle}
# the compilers write their temporary files in TMPDIR: keep them out of
# /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_librsvg
S=$D/stage/brim_librsvg
B=/usr/brimbelle
W=$D/build/rsvg
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
OVERLAY="brim_libcroco brim_gtk3"
. $D/tools/overlay.sh

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/librsvg-$V.tar.xz | tar xf -
cd librsvg-$V
# the patch: librsvg 2.40 against the headers of libxml2 2.15
# (brim_libxml2): parser.h in place of SAX.h, and the const xmlError of
# libxml2 2.12; the realpath of IRIX, which does not allocate the path
# (rsvg_allow_load refused every file an SVG refers to); the flags of an
# arc written without separators ("a1 1 0 00-1.02 1", in the icons of
# Adwaita), which the path parser read as one number
patch -p1 < $K/librsvg-$V-irix.patch > $W/patch.log 2>&1 || { cat $W/patch.log >&2; exit 1; }
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library.
# -diag_error 1035,1196: a function used without its declaration, or a
#   prototype that does not match, stops the build.
# LDFLAGS: the run path, for the tests of configure and for the library
#   (-Wl,: libtool takes a bare -rpath for its own).
# --disable-Bsymbolic: configure asks for -Bsymbolic-functions by
#   default, which ld32 has not.
# MIPSpro does not know the -pthread of gmodule-2.0.pc and gthread-2.0.pc
#   (brim_glib): pkg-config is given through a wrapper that drops it.
cat > $W/pkg-config <<'EOP'
#!/bin/sh
# pkg-config without the -pthread that MIPSpro does not know
out=`/usr/brimbelle/bin/pkg-config "$@"` || exit $?
[ -n "$out" ] && echo "$out" | sed 's/-pthread//g'
exit 0
EOP
chmod 755 $W/pkg-config
CC="c99 -n32" CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196" \
CPPFLAGS="-I$B/include" LDFLAGS="-L$OV/lib32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
PKG_CONFIG=$W/pkg-config \
bash ./configure --prefix=$B --libdir=$B/lib32 --disable-dependency-tracking \
	--disable-Bsymbolic --disable-introspection --disable-vala \
	--disable-gtk-doc --enable-pixbuf-loader > $W/configure.log 2>&1 ||
	{ tail -30 $W/configure.log >&2; exit 1; }
sed -n '/^librsvg-/,$p' $W/configure.log
# -k: every error of the build at once
if gmake -k > $W/make.log 2>&1; then :; else
	perl -ne 'if ($e) { s/^\s+//; print "$f: $_"; $e = 0 } if (/^cc-\d+ c99: ERROR File = (\S+), Line = (\d+)/) { $f = "$1:$2"; $e = 1 }' $W/make.log | sort -u >&2
	tail -5 $W/make.log >&2
	exit 1
fi
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`," \
	"`egrep -c 'Unrecognized option' $W/make.log || true` unknown options"
# the warnings of MIPSpro: their number and the first line of their text
perl -ne 'if ($w) { s/^\s+//; print "$c $_"; $w = 0 } if (/^(cc-\d+) c99: WARNING/) { $c = $1; $w = 1 }' $W/make.log |
	sort | uniq -c | sort -rn

# the tests (gmake check): loading, dimensions, errors, styles, crash
# tests, and the reference renderings (rsvg-test: the W3C SVG 1.1 test
# suite and others, each SVG drawn and compared with its PNG)
gmake -k check > $W/check.log 2>&1 || true
for t in tests/*.log; do
	[ -f $t ] || continue
	# (|| true: egrep -c answers 1 for no line, and under set -e the ksh of
	# IRIX stops on a command substitution that fails, even in an argument)
	echo "$t: `egrep -c '^ok ' $t || true` ok, `egrep -c '^not ok ' $t || true` not ok"
done
egrep '^# (TOTAL|PASS|SKIP|XFAIL|FAIL|XPASS|ERROR):' tests/test-suite.log 2>/dev/null || tail -20 $W/check.log

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
cd $S$B
rm -f lib32/*.la lib32/gdk-pixbuf-2.0/2.10.0/loaders/*.la lib32/gdk-pixbuf-2.0/2.10.0/loaders/*.a
rm -f lib32/gdk-pixbuf-2.0/2.10.0/loaders.cache
rm -rf share/gtk-doc
# rsvg-convert, rsvg-view-3: libtool installed the programs of .libs as
# they are, with the build directory in their run path
# (hardcode_action=immediate, no relink command): linked again by hand
# against the staged library, with the libraries of the Makefile and
# /usr/brimbelle/lib32 as the only run path
M=$W/librsvg-$V/Makefile
mvar () { sed -n "s/^$1 = //p" $M; }
c99 -n32 -mips4 -TARG:proc=r12000 -O2 -o bin/rsvg-convert \
	$W/librsvg-$V/rsvg_convert-rsvg-convert.o $W/librsvg-$V/rsvg_convert-rsvg-size-callback.o \
	-L$S$B/lib32 -lrsvg-2 `mvar RSVG_CONVERT_LIBS` -lm -Wl,-rpath,$B/lib32
c99 -n32 -mips4 -TARG:proc=r12000 -O2 -o bin/rsvg-view-3 \
	$W/librsvg-$V/rsvg_view_3-test-display.o \
	-L$S$B/lib32 -lrsvg-2 `mvar GTK3_LIBS` `mvar LIBRSVG_LIBS` `mvar GTHREAD_LIBS` -lm \
	-Wl,-rpath,$B/lib32
/usr/bin/strip bin/rsvg-convert bin/rsvg-view-3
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
# no path of /usr/local, Nekoware or the build in the files. MIPSpro
# writes DWARF (.debug_info, .debug_line) even without -g, which names
# the directory of compilation of each object: the shared objects and
# programs are checked as gendist ships them, stripped (strip -f); the
# static library keeps it (as libxml2.a), the directories of $W only.
# librsvg-2.so: the font of the test suite in the source directory
# (rsvg-cairo-draw.c), used only after rsvg_handle_internal_set_testing.
for f in `find . -type f -print`; do
	g=$f; x="^ld32::"
	case "`file $f`" in
	*ELF*) cp $f $W/strip.tmp; /usr/bin/strip -f $W/strip.tmp; g=$W/strip.tmp
		x="^ld32::|^$W/librsvg-$V/tests/resources/LiberationSans-Regular\.ttf\$" ;;
	*) case $f in *.a) x="^ld32::|^$W/" ;; esac ;;
	esac
	if /usr/bin/strings -a $g | egrep -v "$x" | egrep "/usr/(local|nekoware)|$D/" > $W/paths.txt; then
		echo "build.sh: $f:" >&2; sort -u $W/paths.txt | sed 5q >&2; exit 1
	fi
done
sh $D/tools/symcheck.sh $S $OV/lib32 > $W/sym.list ||
	{ echo "build.sh: symbols that no library defines:" >&2; cat $W/sym.list >&2; exit 1; }
echo "librsvg-2.0.pc: `sed -n 's/^Requires: //p' lib32/pkgconfig/librsvg-2.0.pc`"

# a program built by gcc on the staged library built by MIPSpro: an SVG
# drawn by librsvg into a Cairo surface, and the same SVG loaded through
# gdk-pixbuf with the staged loader (as GTK loads an SVG icon)
cat > $W/abi.c <<'EOC'
#include <stdio.h>
#include <string.h>
#include <librsvg/rsvg.h>

static const char svg[] =
	"<svg xmlns='http://www.w3.org/2000/svg' width='40' height='20'>"
	"<rect width='40' height='20' fill='white'/>"
	"<circle cx='10' cy='10' r='8' fill='#ff0000'/>"
	"<rect x='24' y='2' width='14' height='16' fill='#0000ff'/>"
	"</svg>";

int
main (int argc, char **argv)
{
	RsvgHandle *h;
	RsvgDimensionData dim;
	cairo_surface_t *s;
	cairo_t *cr;
	unsigned char *d;
	unsigned int red, blue;
	GdkPixbuf *p;
	GError *e = NULL;
	int stride, ok = 1;
	const guchar *px;

	h = rsvg_handle_new_from_data ((const guint8 *) svg, strlen (svg), &e);
	if (h == NULL) {
		printf ("librsvg: FAILED (%s)\n", e->message);
		return 1;
	}
	rsvg_handle_get_dimensions (h, &dim);
	s = cairo_image_surface_create (CAIRO_FORMAT_ARGB32, dim.width, dim.height);
	cr = cairo_create (s);
	rsvg_handle_render_cairo (h, cr);
	cairo_destroy (cr);
	cairo_surface_flush (s);
	d = cairo_image_surface_get_data (s);
	stride = cairo_image_surface_get_stride (s);
	/* ARGB32 in native order: a 32-bit word 0xAARRGGBB */
	red = *(unsigned int *) (d + 10 * stride + 10 * 4);
	blue = *(unsigned int *) (d + 10 * stride + 30 * 4);
	printf ("cairo: %dx%d, circle 0x%08x, square 0x%08x\n", dim.width,
		dim.height, red, blue);
	if (dim.width != 40 || dim.height != 20 || red != 0xffff0000 ||
	    blue != 0xff0000ff)
		ok = 0;
	cairo_surface_destroy (s);
	g_object_unref (h);

	p = gdk_pixbuf_new_from_file_at_size (argv[1], 80, 40, &e);
	if (p == NULL) {
		printf ("gdk-pixbuf: FAILED (%s)\n", e->message);
		return 1;
	}
	px = gdk_pixbuf_read_pixels (p) + 20 * gdk_pixbuf_get_rowstride (p) +
		20 * gdk_pixbuf_get_n_channels (p);
	printf ("gdk-pixbuf: %dx%d, circle %d,%d,%d\n", gdk_pixbuf_get_width (p),
		gdk_pixbuf_get_height (p), px[0], px[1], px[2]);
	if (gdk_pixbuf_get_width (p) != 80 || px[0] != 255 || px[1] != 0 || px[2] != 0)
		ok = 0;
	g_object_unref (p);
	printf ("librsvg %s: %s\n", LIBRSVG_VERSION, ok ? "ok" : "FAILED");
	return !ok;
}
EOC
# the same SVG in a file, for gdk-pixbuf
perl -ne 'print $1 while /"(<[^"]*)"/g' $W/abi.c > $W/abi.svg
$B/gcc-4.7/bin/gcc -mabi=n32 -mips4 -O2 -std=gnu99 -D_SGI_MP_SOURCE \
	-I$S$B/include/librsvg-2.0 `$W/pkg-config --cflags gdk-pixbuf-2.0 cairo glib-2.0` \
	-o $W/abi $W/abi.c -L$S$B/lib32 -L$OV/lib32 -L$B/lib32 -lrsvg-2 \
	-lgdk_pixbuf-2.0 -lcairo -lgobject-2.0 -lglib-2.0 -Wl,-rpath,$B/lib32
# the loader cache of the staged loader, as the exit operation writes it
_RLDN32_ROOT=$S:$D/build/overlay:/ gdk-pixbuf-query-loaders \
	$S$B/lib32/gdk-pixbuf-2.0/2.10.0/loaders/libpixbufloader-svg.so > $W/loaders.cache
egrep '^"' $W/loaders.cache | sed 3q
(cd $W && GDK_PIXBUF_MODULE_FILE=$W/loaders.cache _RLDN32_ROOT=$S:$D/build/overlay:/ ./abi $W/abi.svg) ||
	{ echo "build.sh: the ABI test failed" >&2; exit 1; }

# the path data as the optimizers write it: each SVG drawn by the staged
# library as it is, and written out in full by svgnorm.pl (a space
# between every number, the arc flags apart); rsvgsum gives a hash of
# the pixels of each drawing, and the two must be the same. The SVGs:
# the play icon of Adwaita, and every SVG of the Adwaita theme if
# brim_adwaita_icon_theme is installed (373 of its 547 SVGs differed
# before the arc fix of the patch: their symbolic icons were garbled).
$B/gcc-4.7/bin/gcc -mabi=n32 -mips4 -O2 -std=gnu99 -D_SGI_MP_SOURCE \
	-I$S$B/include/librsvg-2.0 `$W/pkg-config --cflags gdk-pixbuf-2.0 cairo glib-2.0` \
	-o $W/rsvgsum $K/rsvgsum.c -L$S$B/lib32 -L$OV/lib32 -L$B/lib32 -lrsvg-2 \
	-lgdk_pixbuf-2.0 -lcairo -lgobject-2.0 -lglib-2.0 -Wl,-rpath,$B/lib32
rm -rf $W/icons
mkdir $W/icons
cat > $W/icons/play.svg <<'EOS'
<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16"><path fill="#474747" d="M5.022 3a1 1 0 00-1.02 1v8a1 1 0 001.496.87l6.999-4a1 1 0 000-1.74l-6.999-4A1 1 0 005.022 3zm.98 2.725L9.982 8l-3.98 2.275z"/></svg>
EOS
A=$B/share/icons/Adwaita/scalable
{ echo $W/icons/play.svg; if [ -d $A ]; then find $A -name '*.svg' -print | sort; fi; } > $W/icons/list
n=0
while read f; do
	n=`expr $n + 1`
	perl $K/svgnorm.pl $f > $W/icons/n$n.svg || { echo "build.sh: svgnorm.pl $f failed" >&2; exit 1; }
	echo $W/icons/n$n.svg
done < $W/icons/list > $W/icons/nlist
_RLDN32_ROOT=$S:$D/build/overlay:/ $W/rsvgsum < $W/icons/list > $W/icons/a.sum
_RLDN32_ROOT=$S:$D/build/overlay:/ $W/rsvgsum < $W/icons/nlist > $W/icons/b.sum
if egrep ' ERROR ' $W/icons/a.sum $W/icons/b.sum; then
	echo "build.sh: SVG files not loaded" >&2; exit 1
fi
paste -d ' ' $W/icons/a.sum $W/icons/b.sum | awk '$2 != $4 { print $1 }' > $W/icons/diff
echo "paths: `wc -l < $W/icons/list | tr -d ' '` SVGs, `wc -l < $W/icons/diff | tr -d ' '` drawn otherwise once written out"
if [ -s $W/icons/diff ]; then
	sed 's|.*/||' $W/icons/diff | sed 20q >&2
	echo "build.sh: the path parser reads the compact paths wrong" >&2; exit 1
fi

mkdir -p src/brim_librsvg
cp $D/dl/librsvg-$V.tar.xz $K/librsvg-$V-irix.patch $K/rsvgsum.c $K/svgnorm.pl src/brim_librsvg/
find . \( -type f -o -type l \) -print | sort | egrep -v '/include/'
echo "`find include -type f -print | wc -l` headers"
