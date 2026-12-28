#!/bin/sh
# build.sh: build pango 1.58.3 (the text layout library of GTK) for
# brim_pango with Meson (brim_meson), samu (brim_samurai) and gcc 9.5.0
# (brim_gcc9): Meson does not know MIPSpro, pango is C11 (gnu11). It
# needs HarfBuzz 11.0.0 or later (brim_harfbuzz 15.2.0, built by g++ 9)
# and fontconfig 2.17 or later (brim_fontconfig 2.18.4).
# Install it in stage/brim_pango, check it, then run its tests.
# build.sh [all|build|test]: "build" stops before the tests, "test" runs
# them alone in the tree of the last build.
set -e
V=1.58.3
STEP=${1:-all}
D=${BRIM:-$HOME/brimbelle}
# the compilers and the tests write their temporary files in TMPDIR:
# keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_pango
S=$D/stage/brim_pango
B=/usr/brimbelle
W=$D/build/pango
# gcc of brim_gcc9; ar is the GNU ar of brim_gcc (gcc-ar of GCC 9 needs
# the LTO plugin, which brim_gcc9 has not)
PATH=$B/gcc-9/bin:$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
# HarfBuzz 15.2.0 from its stage while it is not installed
OVERLAY="brim_harfbuzz"
. $D/tools/overlay.sh

run_tests() {
	# the tests of pango (meson test): the attributes, the line breaking
	# (with the break tests of Unicode in the archive), the itemizing, the
	# layouts...
	cd $W/pango-$V
	# rld searches the RPATH (/usr/brimbelle/lib32) before
	# LD_LIBRARYN32_PATH: while brim_harfbuzz 15.2.0 is not installed, the
	# test programs would load the HarfBuzz 2.4.0 of /usr/brimbelle; the
	# stage of brim_harfbuzz goes first in the root path of rld instead.
	# --no-rebuild: the overlay is made again by each run of this script
	# (new times), samu would compile everything again.
	case " $OVUSED " in *" brim_harfbuzz "*)
		_RLDN32_ROOT=$D/stage/brim_harfbuzz:/; export _RLDN32_ROOT ;;
	esac
	meson test -C _build --no-rebuild --num-processes 1 --timeout-multiplier 5 \
		> $W/check.log 2>&1 || true
	cp _build/meson-logs/testlog.txt $W/testlog.txt
	egrep "^ *[0-9]+/[0-9]+ |^(Ok|Expected Fail|Fail|Unexpected Pass|Skipped|Timeout):" $W/check.log || true
	bad=`egrep "^ *[0-9]+/[0-9]+ .* (FAIL|TIMEOUT|ERROR)" $W/check.log || true`
	# Two tests depend on the fonts of the system, and are run again:
	# - test-font asks for "Cantarell 11" (plain, Small-Caps, All-Small-Caps,
	#   Unicase) and checks the description of the font it gets: without
	#   Cantarell (not in brimbelle), fontconfig gives DejaVu Sans. It is
	#   run again with the fonts of the tests (tests/fonts, Cantarell-VF.otf
	#   among them) added to fontconfig: all its tests have to pass.
	# - /pango/font/boxes/font-metrics (test-font-data) measures the
	#   letters of a sample sentence and the digits in a font that has only
	#   17 capitals (tests/fonts/boxes.ttf): they come from the fallback
	#   font, DejaVu Sans here (digits of 64 px at 100 px), not that of the
	#   system of upstream (57 px). test-font-data is run again without it:
	#   its other tests have to pass.
	known="pango:test-font|pango:test-font-data"
	other=`echo "$bad" | egrep -v " ($known) " || true`
	if [ -n "$bad" ] && [ -z "$other" ]; then
		cat > $W/fc-tests.conf <<EOF
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig>
  <include>$B/etc/fonts/fonts.conf</include>
  <dir>$W/pango-$V/tests/fonts</dir>
  <cachedir>$W/fc-cache</cachedir>
</fontconfig>
EOF
		ok=1
		for t in "test-font" "test-font-data -s /pango/font/boxes/font-metrics"; do
			# (no "$@": with no argument, the sh of IRIX gives it as one
			# empty argument; and "|| true" in each `...`: with set -e,
			# the sh of IRIX stops when a command in backquotes fails, as
			# egrep -c finding nothing)
			n=`echo $t | sed 's/ .*//'`
			a=`echo $t | sed 's/^[^ ]*//'`
			FONTCONFIG_FILE=$W/fc-tests.conf srcdir=$PWD/tests \
			G_TEST_SRCDIR=$PWD/tests G_TEST_BUILDDIR=$PWD/_build/tests \
			LC_ALL=en_US.UTF-8 _build/tests/$n -k --tap $a > $W/$n.log 2>&1 || ok=0
			echo "$n$a, with the fonts of the tests: `egrep -c '^ok ' $W/$n.log || true` ok, `egrep -c '^not ok ' $W/$n.log || true` not ok"
			if egrep "^not ok |^Bail out" $W/$n.log > /dev/null; then ok=0; fi
			egrep "^ok [0-9]+ " $W/$n.log | egrep -v "# SKIP" > /dev/null || ok=0
		done
		if [ $ok = 1 ]; then bad=; fi
	fi
	if [ -n "$bad" ]; then echo "build.sh: tests failed:" >&2; echo "$bad" >&2; exit 1; fi
}
if [ "$STEP" = test ]; then run_tests; exit 0; fi

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/pango-$V.tar.xz | tar xf -
cd pango-$V
# The IRIX patch: utils/meson.build links pango-view, whose viewer-x.c
# calls Xlib itself, with libX11 (x11.pc of brim_x11pc): the xft.pc and
# xrender.pc of brimbelle require it privately only.
patch -p1 -s < $K/pango-$V-irix.patch
if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library.
# -Doptimization=2: the release buildtype would be -O3.
# The backends: cairo (brim_cairo), FreeType and fontconfig, Xft
#   (brim_libxft, for the programs that draw with Xft). libthai (the
#   line breaking of Thai) is not in brimbelle, sysprof neither. No man
#   pages (help2man), no examples (not installed).
F="-mabi=n32 -mips4 -mtune=r12000 -D_SGI_MP_SOURCE"
CC=gcc AR=$B/gcc-4.7/bin/ar CFLAGS="$F" \
LDFLAGS="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
meson setup --prefix=$B --libdir=lib32 --wrap-mode=nodownload \
	-Doptimization=2 -Ddebug=false -Db_colorout=never -Ddefault_library=both \
	-Dintrospection=disabled -Ddocumentation=false -Dman-pages=false \
	-Dbuild-testsuite=true -Dbuild-examples=false \
	-Dfontconfig=enabled -Dfreetype=enabled -Dcairo=enabled -Dxft=enabled \
	-Dlibthai=disabled -Dsysprof=disabled \
	_build > $W/setup.log 2>&1 || { tail -30 $W/setup.log >&2; exit 1; }
egrep "Run-time dependency|C compiler for|static linker" $W/setup.log || true
meson compile -C _build > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `grep -c 'warning:' $W/make.log || true`"

rm -rf $S
meson install -C _build --destdir $S > $W/install.log 2>&1 ||
	{ tail -30 $W/install.log >&2; exit 1; }
cd $S$B
file lib32/libpango*.so.*.* bin/*
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in lib32/libpango*.so.*.* bin/*; do
	case "`file $f`" in *ELF*) ;; *) continue ;; esac
	echo "$f:" `elfdump -L $f | egrep 'SONAME|NEEDED|RPATH' | awk '{print $3}'`
	case "`elfdump -L $f | egrep RPATH || true`" in
	*build*|*stage*|*overlay*|*gcc-*) echo "build.sh: $f: bad run path" >&2; exit 1 ;;
	esac
done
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
for f in lib32/pkgconfig/*.pc; do echo "$f: `sed -n 's/^Requires: //p' $f`"; done

# a program built by MIPSpro on the staged libraries built by gcc: a
# line of text laid out and drawn by pangocairo (fontconfig, FreeType,
# HarfBuzz) into an image, its size, the dark pixels, the glyphs not
# found, and the base direction of a Hebrew word (fribidi)
cat > $W/abi.c <<'EOC'
#include <stdio.h>
#include <pango/pangocairo.h>

int
main (void)
{
	cairo_surface_t *s = cairo_image_surface_create (CAIRO_FORMAT_RGB24, 240, 40);
	cairo_t *cr = cairo_create (s);
	PangoLayout *l;
	PangoFontDescription *d;
	PangoFont *f;
	PangoFontDescription *fd;
	char *name;
	unsigned char *p;
	int w, h, x, y, dark = 0, bad = 0, unknown;

	cairo_set_source_rgb (cr, 1, 1, 1);
	cairo_paint (cr);
	cairo_set_source_rgb (cr, 0, 0, 0);
	l = pango_cairo_create_layout (cr);
	d = pango_font_description_from_string ("Sans 14");
	pango_layout_set_font_description (l, d);
	pango_layout_set_text (l, "Hello, IRIX 6.5", -1);
	pango_layout_get_pixel_size (l, &w, &h);
	unknown = pango_layout_get_unknown_glyphs_count (l);
	pango_cairo_show_layout (cr, l);
	cairo_surface_flush (s);
	p = cairo_image_surface_get_data (s);
	for (y = 0; y < 40; y++)
		for (x = 0; x < 240; x++)
			if (p[y * cairo_image_surface_get_stride (s) + 4 * x + 1] < 128)
				dark++;
	f = pango_context_load_font (pango_layout_get_context (l), d);
	fd = f ? pango_font_describe (f) : NULL;
	name = fd ? pango_font_description_to_string (fd) : g_strdup ("?");
	if (w < 50 || h < 10 || dark < 50 || unknown != 0 ||
	    pango_layout_get_line_count (l) != 1)
		bad |= 1;
	if (pango_find_base_dir ("\327\251\327\234\327\225\327\235", -1) != PANGO_DIRECTION_RTL)
		bad |= 2;
	printf ("pango %s: %dx%d, %d dark pixels, %d unknown glyphs, font %s: %s\n",
		pango_version_string (), w, h, dark, unknown, name, bad ? "FAILED" : "ok");
	cairo_surface_write_to_png (s, "abi.png");
	return bad;
}
EOC
c99 -n32 -mips4 -O2 -I$S$B/include/pango-1.0 `pkg-config --cflags cairo harfbuzz gobject-2.0` \
	-o $W/abi $W/abi.c -L$S$B/lib32 -L$OV/lib32 -L$B/lib32 -lpangocairo-1.0 \
	-lpango-1.0 -lgobject-2.0 -lglib-2.0 -lcairo -rpath $B/lib32
# the stages themselves in the root path of rld, not build/overlay (made
# again by the next build script)
(cd $W && _RLDN32_ROOT=$S:$D/stage/brim_harfbuzz:/ ./abi) ||
	{ echo "build.sh: the ABI test failed" >&2; exit 1; }

cd $S$B
mkdir -p src/brim_pango
cp $D/dl/pango-$V.tar.xz $K/pango-$V-irix.patch src/brim_pango/
find . \( -type f -o -type l \) -print | sort | egrep -v '/include/'
echo "`find include -type f -print | wc -l` headers"

if [ "$STEP" != build ]; then run_tests; fi
