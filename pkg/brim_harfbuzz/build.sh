#!/bin/sh
# build.sh: build HarfBuzz 15.2.0 (the OpenType text shaping engine of
# pango) for brim_harfbuzz with Meson (brim_meson), samu (brim_samurai)
# and gcc/g++ 9.5.0 (brim_gcc9): HarfBuzz is C++11, which MIPSpro has
# not, and g++ 4.7 (brim_gcc) compiles no release after 2.4.0. Install it
# in stage/brim_harfbuzz, check it, then run its tests.
# build.sh [all|build|resume|test]: "build" stops before the tests;
# "resume" goes on with the build in the tree of the last one (after a
# change of the patch applied there by hand), then installs and checks;
# "test" runs the tests alone in the tree of the last build.
set -e
V=15.2.0
STEP=${1:-all}
D=${BRIM:-$HOME/brimbelle}
# the compilers and the tests write their temporary files in TMPDIR:
# keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_harfbuzz
S=$D/stage/brim_harfbuzz
B=/usr/brimbelle
W=$D/build/harfbuzz
# gcc and g++ of brim_gcc9; ar and nm are the GNU binutils of brim_gcc
# (gcc-ar of GCC 9 needs the LTO plugin, which brim_gcc9 has not)
PATH=$B/gcc-9/bin:$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
NM=$B/gcc-4.7/bin/nm
# -D_SGI_MP_SOURCE: see below
F="-mabi=n32 -mips4 -mtune=r12000 -D_SGI_MP_SOURCE"

run_tests() {
	# the tests (meson test): those of the library (src: the symbols,
	# headers, static initializers...), of the API (test/api, GLib), of
	# the shaping (test/shape: hb-shape on the fonts of the tests, by
	# python3), of the subsetter (test/subset) and of the fuzzers on
	# their corpora
	cd $W/harfbuzz-$V
	meson test -C _build --num-processes 1 --timeout-multiplier 5 \
		> $W/check.log 2>&1 || true
	cp _build/meson-logs/testlog.txt $W/testlog.txt
	egrep "^ *[0-9]+/[0-9]+ |^(Ok|Expected Fail|Fail|Unexpected Pass|Skipped|Timeout):" $W/check.log || true
	bad=`egrep "^ *[0-9]+/[0-9]+ .* (FAIL|TIMEOUT|ERROR)" $W/check.log || true`
	# Three failures are those of IRIX, checked here instead:
	# - check-symbols reads the symbols with GNU nm and grep, and finds the
	#   internal ones exported (gcc ignores the visibility attributes on
	#   IRIX); build.sh checks the .def files against the libraries.
	# - test-cff encodes subnormal numbers (4.9e-324...), which the FPU
	#   flushes to zero: IRIX starts the programs with the FS bit set. It
	#   has to pass with the bit cleared by a preloaded constructor.
	# - test-number also parses subnormal numbers, and compares the sign of
	#   "-0.0", "-0"... parsed by HarfBuzz (right: negative) with strtod(),
	#   whose IRIX version gives +0. Built again without those 5 checks of
	#   strtod, it has to pass with the FS bit cleared.
	known="harfbuzz:check-symbols|harfbuzz:test-cff|harfbuzz:test-number"
	bad=`echo "$bad" | egrep -v " ($known) " || true`
	cat > $W/fsclear.c <<'EOC'
#include <sys/fpu.h>
/* IRIX starts programs with the FS bit set (denormals flushed to zero) */
static void __attribute__ ((constructor)) clear_fs (void)
{ union fpc_csr f; f.fc_word = get_fpc_csr (); f.fc_struct.flush = 0; set_fpc_csr (f.fc_word); }
EOC
	gcc -mabi=n32 -shared -o $W/fsclear.so $W/fsclear.c
	# (the tree is a meson build: $W/test-number-nz is linked like
	# src/test-number, with its hb-number.cc.o)
	cd _build
	perl -ne 'print unless /signbit \(strtod/' ../src/test-number.cc > $W/test-number-nz.cc
	g++ -Isrc/test-number.p -Isrc -I../src -I. -I.. -I$B/include/glib-2.0 \
		-I$B/lib32/glib-2.0/include -D_GLIBCXX_ASSERTIONS=1 -D_FILE_OFFSET_BITS=64 \
		-std=c++11 -O2 -fno-exceptions -fno-rtti -fno-threadsafe-statics \
		-DHAVE_CONFIG_H $F -pthread -DMAIN -UNDEBUG -c -o $W/test-number-nz.o \
		$W/test-number-nz.cc 2> $W/test-number-nz.log ||
		{ cat $W/test-number-nz.log >&2; exit 1; }
	g++ -mabi=n32 -o $W/test-number-nz $W/test-number-nz.o src/test-number.p/hb-number.cc.o \
		-L$B/lib32 -Wl,-rpath,$PWD/src -Wl,-rpath,$B/lib32 src/libharfbuzz.so.1.61520.0 \
		-lpthread -lm >> $W/test-number-nz.log 2>&1 ||
		{ cat $W/test-number-nz.log >&2; exit 1; }
	for t in src/test-cff $W/test-number-nz; do
		if _RLD_LIST="$W/fsclear.so:DEFAULT" $t > $W/fs.out 2>&1; then
			echo "$t, denormals not flushed: passed"
		else
			bad="$bad
$t, denormals not flushed: `cat $W/fs.out`"
		fi
	done
	rm -f core
	cd ..
	if [ -n "$bad" ]; then echo "build.sh: tests failed:" >&2; echo "$bad" >&2; exit 1; fi
	echo "build.sh: tests passed (but the 3 failures of IRIX above)"
}
if [ "$STEP" = test ]; then run_tests; exit 0; fi

if [ "$STEP" = resume ]; then
	cd $W/harfbuzz-$V
else
rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/harfbuzz-$V.tar.xz | tar xf -
cd harfbuzz-$V
# The IRIX patch: the soname libharfbuzz.so.1 of 2.4.0 kept (libtool
# numbered the IRIX libraries one higher than the Linux ones, and the
# programs of brimbelle need it); a constant NaN (the NAN of IRIX is an
# extern const float); for the tests, test-blob.c and test-ot-layout.c map
# anonymous memory with MAP_ANON, which IRIX has not: /dev/zero instead.
patch -p1 -s < $K/harfbuzz-$V-irix.patch
if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library.
# -Doptimization=2 -Ddebug=false: the default buildtype of HarfBuzz is
#   debugoptimized.
# The libraries: harfbuzz, harfbuzz-subset, and the new raster (PNG
#   output by brim_libpng), vector (SVG, compressed by zlib) and gpu
#   ones, as upstream builds them. Not built: harfbuzz-gobject (no GObject
#   introspection; pango does not use it), harfbuzz-cairo and hb-view
#   (as in 2.4.0-1), the ICU, graphite2 and chafa support (not in
#   brimbelle), the hb-gpu demo (GLFW, GLEW). The Unicode functions are
#   those of GLib (brim_glib) and the builtin UCDN.
CC=gcc CXX=g++ AR=$B/gcc-4.7/bin/ar CFLAGS="$F" CXXFLAGS="$F" \
LDFLAGS="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
meson setup --prefix=$B --libdir=lib32 --wrap-mode=nodownload \
	-Doptimization=2 -Ddebug=false -Db_colorout=never -Ddefault_library=both \
	-Dglib=enabled -Dgobject=disabled -Dcairo=disabled -Dchafa=disabled \
	-Dicu=disabled -Dgraphite=disabled -Dgraphite2=disabled \
	-Dfreetype=enabled -Dpng=enabled -Dzlib=enabled \
	-Draster=enabled -Dvector=enabled -Dgpu=enabled -Dgpu_demo=disabled \
	-Dsubset=enabled -Dintrospection=disabled -Ddocs=disabled \
	-Dtests=enabled -Dutilities=enabled -Dbenchmark=disabled \
	_build > $W/setup.log 2>&1 || { tail -30 $W/setup.log >&2; exit 1; }
egrep "Run-time dependency|C\+\+ compiler for|C compiler for|static linker" $W/setup.log || true
sed -n '/^ *Unicode callbacks/,$p' $W/setup.log | sed 40q
fi
meson compile -C _build > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `grep -c 'warning:' $W/make.log || true`"

rm -rf $S
meson install -C _build --destdir $S > $W/install.log 2>&1 ||
	{ tail -30 $W/install.log >&2; exit 1; }
cd $S$B
for f in bin/*; do /usr/bin/strip $f; done
file bin/* lib32/libharfbuzz*.so.*.*
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in lib32/libharfbuzz*.so.*.* bin/*; do
	echo "$f:" `elfdump -L $f | egrep 'SONAME|NEEDED|RPATH' | awk '{print $3}'`
	case "`elfdump -L $f | egrep RPATH || true`" in
	*build*|*stage*|*gcc-*) echo "build.sh: $f: bad run path" >&2; exit 1 ;;
	esac
	# HarfBuzz is linked by the C linker: no libstdc++ in it
	if $NM $f | egrep ' [TDBRU] _ZNSt| [TDBRU] _ZSt' > /dev/null; then
		echo "build.sh: $f: libstdc++ symbols" >&2; exit 1
	fi
done
echo "exported: `$NM -D --defined-only lib32/libharfbuzz.so.*.* | egrep -c ' [TDBR] hb_'` hb_," \
	"`$NM -D --defined-only lib32/libharfbuzz.so.*.* | egrep -vc ' [TDBR] hb_| [aA] '` others"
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
for f in lib32/pkgconfig/*.pc; do echo "$f: `sed -n 's/^Requires: //p;s/^Requires.private: /private: /p' $f | tr '\n' ' '`"; done

# a program built by MIPSpro on the staged library built by gcc: shape
# "abc" with a Roboto of the tests (its glyphs, advances and clusters),
# the nominal glyph of a character, and the Unicode functions
cat > $W/abi.c <<'EOC'
#include <stdio.h>
#include <hb.h>
#include <hb-ot.h>

int
main (int argc, char **argv)
{
	hb_blob_t *blob = hb_blob_create_from_file (argv[1]);
	hb_face_t *face = hb_face_create (blob, 0);
	hb_font_t *font = hb_font_create (face);
	hb_buffer_t *buf = hb_buffer_create ();
	hb_glyph_info_t *info;
	hb_glyph_position_t *pos;
	hb_codepoint_t g = 0;
	unsigned int i, n;
	int bad = 0;

	hb_ot_font_set_funcs (font);
	hb_buffer_add_utf8 (buf, "abc", -1, 0, -1);
	hb_buffer_guess_segment_properties (buf);
	hb_shape (font, buf, NULL, 0);
	info = hb_buffer_get_glyph_infos (buf, &n);
	pos = hb_buffer_get_glyph_positions (buf, NULL);
	printf ("upem %u, %u glyphs:", hb_face_get_upem (face), n);
	for (i = 0; i < n; i++) {
		printf (" %u+%d", info[i].codepoint, pos[i].x_advance);
		if (info[i].codepoint == 0 || pos[i].x_advance <= 0 ||
		    info[i].cluster != i)
			bad |= 1;
	}
	printf ("\n");
	if (n != 3 || hb_buffer_get_direction (buf) != HB_DIRECTION_LTR)
		bad |= 2;
	if (!hb_font_get_nominal_glyph (font, 'b', &g) || n < 2 ||
	    g != info[1].codepoint)
		bad |= 4;
	if (hb_unicode_general_category (hb_unicode_funcs_get_default (),
		0x05D0) != HB_UNICODE_GENERAL_CATEGORY_OTHER_LETTER ||
	    hb_script_get_horizontal_direction (HB_SCRIPT_HEBREW) != HB_DIRECTION_RTL)
		bad |= 8;
	hb_buffer_destroy (buf);
	hb_font_destroy (font);
	hb_face_destroy (face);
	hb_blob_destroy (blob);
	printf ("harfbuzz %s: %s\n", hb_version_string (), bad ? "FAILED" : "ok");
	return bad;
}
EOC
c99 -n32 -mips4 -O2 -I$S$B/include/harfbuzz -o $W/abi $W/abi.c \
	-L$S$B/lib32 -lharfbuzz -rpath $B/lib32
_RLDN32_ROOT=$S:/ $W/abi $W/harfbuzz-$V/test/api/fonts/Roboto-Regular.abc.ttf ||
	{ echo "build.sh: the ABI test failed" >&2; exit 1; }
_RLDN32_ROOT=$S:/ ./bin/hb-shape $W/harfbuzz-$V/test/api/fonts/Roboto-Regular.abc.ttf abc ||
	{ echo "build.sh: hb-shape failed" >&2; exit 1; }

# every symbol of the API (harfbuzz.def and the others, made from the
# headers by gen-def.py) is exported by its library
# (meson makes the .def files for Windows only: made here on purpose)
(cd $W/harfbuzz-$V && ninja -C _build src/harfbuzz.def src/harfbuzz-subset.def \
	src/harfbuzz-raster.def src/harfbuzz-vector.def src/harfbuzz-gpu.def > /dev/null)
cd $W/harfbuzz-$V/_build/src
for d in *.def; do
	l=`basename $d .def`
	sed -n 's/^\(hb_[a-z0-9_]*\)$/\1/p' $d | sort -u > $W/$l-def.txt
	$NM -D --defined-only $S$B/lib32/lib$l.so.*.* |
		awk '{ print $3 }' | egrep '^hb_' | sort -u > $W/$l-exp.txt
	echo "lib$l: `wc -l < $W/$l-def.txt | tr -d ' '` symbols in $l.def, not exported:" \
		`comm -23 $W/$l-def.txt $W/$l-exp.txt`
	if [ ! -s $W/$l-def.txt ] || [ -n "`comm -23 $W/$l-def.txt $W/$l-exp.txt`" ]; then
		echo "build.sh: lib$l: symbols of the API missing" >&2; exit 1
	fi
done

cd $S$B
mkdir -p src/brim_harfbuzz
cp $D/dl/harfbuzz-$V.tar.xz $K/harfbuzz-$V-irix.patch src/brim_harfbuzz/
find . \( -type f -o -type l \) -print | sort | egrep -v '/include/'
echo "`find include -type f -print | wc -l` headers"

case $STEP in build|resume) ;; *) run_tests ;; esac
