#!/bin/sh
# build.sh: build HarfBuzz 2.4.0 (the OpenType text shaping engine of
# pango) for brim_harfbuzz with gcc/g++ 4.7.4 (brim_gcc): HarfBuzz is
# C++11, which MIPSpro has not, and 2.4.0 is the last release that g++
# 4.7, the last gcc for IRIX, compiles (2.6.0 and later need C++11
# features it lacks). Install it in stage/brim_harfbuzz, check it, then
# run its tests.
set -e
V=2.4.0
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
PATH=$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

rm -rf $W
mkdir -p $W
cd $W
bzip2 -dc $D/dl/harfbuzz-$V.tar.bz2 | tar xf -
cd harfbuzz-$V
# The IRIX patch, for the tests only: test/api/test-blob.c maps anonymous
# memory with MAP_ANON, which IRIX has not; it maps /dev/zero instead.
patch -p1 -s < $K/harfbuzz-$V-irix.patch
if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi

# python: the scripts of HarfBuzz (harfbuzz.def for the check of the
# exported symbols, the tests of the shaping and of the subsetter) run
# "/usr/bin/env python"; brimbelle has python3 (brim_python3) only.
mkdir -p $W/bin
ln -s $B/bin/python3 $W/bin/python
PATH=$W/bin:$PATH

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library.
# -Dg_macro__has_attribute_flag_enum=0: the gmacros.h of brim_glib
#   2.90.3 tests it in #if with no fallback for compilers without
#   __has_attribute (gcc 4.7).
# PTHREAD_LIBS=-lpthread: the libc of IRIX has weak stubs of the pthread
#   functions, with which the test of configure links: without it the
#   mutexes of HarfBuzz would be those stubs.
# -std=c++11 (C++ only): g++ 4.7 defaults to C++98, where HarfBuzz makes
#   its static_assert a typedef, an error with the
#   -Werror=unused-local-typedefs of hb.hh (the compilers HarfBuzz is
#   made with default to C++14 or later).
# -Wl,-rpath: the run path of the library and of the test programs of
#   configure (-Wl,: libtool takes a bare -rpath for its own).
# --with-cairo=no: cairo is for hb-view only; ICU, graphite2 and the
#   backends of other systems are not built. The Unicode functions are
#   those of GLib (brim_glib) and the builtin UCDN.
F="-mabi=n32 -mips4 -mtune=r12000 -O2 -D_SGI_MP_SOURCE -Dg_macro__has_attribute_flag_enum=0"
CC=gcc CXX=g++ CFLAGS="$F" CXXFLAGS="-std=c++11 $F" PTHREAD_LIBS=-lpthread PTHREAD_CFLAGS= \
LDFLAGS="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --disable-dependency-tracking \
	--enable-shared --enable-static --disable-gtk-doc --disable-introspection \
	--with-glib=yes --with-gobject=no --with-cairo=no --with-fontconfig=no \
	--with-icu=no --with-graphite2=no --with-freetype=yes --with-uniscribe=no \
	--with-directwrite=no --with-coretext=no > $W/configure.log 2>&1 ||
	{ tail -30 $W/configure.log >&2; exit 1; }
sed -n '/^Build configuration:/,$p' $W/configure.log
egrep 'HAVE_PTHREAD|HAVE_GLIB|HAVE_FREETYPE|HAVE_UCDN|HAVE_ATEXIT|HAVE_MMAP' config.h || true
egrep '^PTHREAD_LIBS|^HBLIBS' src/Makefile || true
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `grep -c 'warning:' $W/make.log || true`"

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
cd $S$B
# libtool cannot relink programs against libraries in DESTDIR on IRIX
# (inherit_rpath): it installed its wrapper scripts. Each wrapper holds
# the relink command, with /usr/brimbelle/lib32 as the only run path; run
# it against the staged libraries (as brim_gettext does).
for f in bin/*; do
	grep "temporary wrapper script for" $f > /dev/null || continue
	relink_command=
	eval "`sed -n '/^relink_command=/p' $f`"
	if [ -z "$relink_command" ]; then echo "build.sh: $f: no relink command" >&2; exit 1; fi
	relink_command=`echo "$relink_command" | sed "s|@OUTPUT@|$S$B/$f.new|; s| -L$B/lib32 | -L$S$B/lib32 -L$B/lib32 |"`
	eval "$relink_command"
	mv $f.new $f
	chmod 755 $f
	echo "build.sh: $f linked again"
done
for f in bin/*; do /usr/bin/strip $f; done
# libtool cannot relink in DESTDIR on IRIX the library that depends on
# another of the package (libharfbuzz-subset) nor the programs either:
# their run path keeps the build directory after /usr/brimbelle/lib32.
# It is cut in place with NULs, as meson install does (the run paths are
# checked below).
for f in lib32/lib*.so.*.* bin/*; do
	perl -0777 -pi -e 's{(/usr/brimbelle/lib32):\Q'$W'\E/[^\0]*}{$1 . "\0" x (length($&) - length($1))}ge' $f
done
rm -f lib32/*.la
# the HTML reference of the API (made beforehand, in the archive) is
# installed even with --disable-gtk-doc: no brimbelle package ships it
rm -rf share/gtk-doc
rmdir share 2>/dev/null || true
# libtool installs them 0644; IRIX shared objects are usually 0755
chmod 755 lib32/lib*.so.*
file bin/* lib32/libharfbuzz*.so.*.*
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in lib32/libharfbuzz*.so.*.* bin/*; do
	echo "$f:" `elfdump -L $f | egrep 'SONAME|NEEDED|RPATH' | awk '{print $3}'`
	case "`elfdump -L $f | egrep RPATH || true`" in
	*build*|*stage*|*gcc-4.7*) echo "build.sh: $f: bad run path" >&2; exit 1 ;;
	esac
done
echo "exported: `/usr/brimbelle/gcc-4.7/bin/nm -D --defined-only lib32/libharfbuzz.so.*.* | egrep -c ' [TDBR] hb_'` hb_," \
	"`/usr/brimbelle/gcc-4.7/bin/nm -D --defined-only lib32/libharfbuzz.so.*.* | egrep -vc ' [TDBR] hb_| [aA] '` others"
for f in `find . -type f -print`; do
	# (/usr/bin/strings, that of IRIX: the strings of the data of a
	# binary; ld32 records its command line, -L paths included, in each
	# binary: not a dependency, mkdist skips it too)
	if /usr/bin/strings $f | egrep -v "^ld32::" | egrep "/usr/(local|nekoware)|$D/" > $W/paths.txt; then
		case $f in
		*.a) echo "build.sh: $f names:"; sort -u $W/paths.txt | sed 3q ;;
		*) echo "build.sh: $f:" >&2; sort -u $W/paths.txt | sed 5q >&2; exit 1 ;;
		esac
	fi
done
sed -n '/^Requires/p;/^Libs/p;/^Cflags/p' lib32/pkgconfig/harfbuzz.pc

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

# the tests: those of the library (src: the symbols, headers, static
# initializers...), of the API (test/api, GLib), of the shaping
# (test/shaping: hb-shape on the fonts of the tests, by python3) and of
# the subsetter (test/subset). _XPG=1: the /bin/sh of IRIX expands $(...)
# only with it.
cd $W/harfbuzz-$V
_XPG=1 gmake -k check > $W/check.log 2>&1 || true
egrep '^(FAIL|XFAIL|XPASS|SKIP|ERROR):' $W/check.log || true
egrep '^Making check in|^# (TOTAL|PASS|FAIL|SKIP|XFAIL|XPASS|ERROR):' $W/check.log |
	awk '/^Making/ { d = $4; next } { print d ": " $0 }'
# check-header-guards.sh (grep -w) and check-symbols.sh (GNU nm and grep,
# and the visibility that gcc 4.7 ignores on IRIX) cannot pass on IRIX:
# their failures are listed, not taken as errors. The symbols of the API
# are compared with harfbuzz.def below instead.
bad=`egrep '^(FAIL|ERROR|XPASS):' $W/check.log | egrep -v ': check-(header-guards|symbols)\.sh$' || true`
if [ -n "$bad" ]; then echo "build.sh: tests failed:" >&2; echo "$bad" >&2; exit 1; fi
# every symbol of harfbuzz.def and harfbuzz-subset.def (made from the
# headers by gen-def.py for the check) is exported by the library
for l in harfbuzz harfbuzz-subset; do
	sed -n 's/^\(hb_[a-z0-9_]*\)$/\1/p' src/$l.def | sort -u > $W/$l-def.txt
	/usr/brimbelle/gcc-4.7/bin/nm -D --defined-only $S$B/lib32/lib$l.so.*.* |
		awk '{ print $3 }' | egrep '^hb_' | sort -u > $W/$l-exp.txt
	echo "lib$l: `wc -l < $W/$l-def.txt | tr -d ' '` symbols in $l.def, not exported:" \
		`comm -23 $W/$l-def.txt $W/$l-exp.txt`
	if [ ! -s $W/$l-def.txt ] || [ -n "`comm -23 $W/$l-def.txt $W/$l-exp.txt`" ]; then
		echo "build.sh: lib$l: symbols of the API missing" >&2; exit 1
	fi
done
cd $S$B
mkdir -p src/brim_harfbuzz
cp $D/dl/harfbuzz-$V.tar.bz2 $K/harfbuzz-$V-irix.patch src/brim_harfbuzz/
find . \( -type f -o -type l \) -print | sort | egrep -v '/include/'
echo "`find include -type f -print | wc -l` headers"
