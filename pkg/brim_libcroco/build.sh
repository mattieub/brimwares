#!/bin/sh
# build.sh: build libcroco 0.6.13 (the CSS2 parsing and selection engine
# of GNOME, for librsvg 2.40) for brim_libcroco with MIPSpro 7.4.4m (c99)
# and brim_gmake, against brim_glib and brim_libxml2. Run its tests,
# install it in stage/brim_libcroco and check it; the ABI test is built
# by gcc.
set -e
V=0.6.13
D=${BRIM:-$HOME/brimbelle}
# the compilers write their temporary files in TMPDIR: keep them out of
# /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libcroco
S=$D/stage/brim_libcroco
B=/usr/brimbelle
W=$D/build/croco
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/libcroco-$V.tar.xz | tar xf -
cd libcroco-$V
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library.
# -diag_error 1035,1196: a function used without its declaration, or a
#   prototype that does not match, stops the build.
# LDFLAGS: the run path, for the tests of configure and for the library
#   (-Wl,: libtool takes a bare -rpath for its own).
# --disable-Bsymbolic: configure asks for -Bsymbolic-functions by
#   default, which ld32 has not.
# CFLAGS again on the command line of gmake: configure appends to it the
#   warning options of gcc (-Wall -Wshadow... -fno-common) that MIPSpro
#   takes with a warning, which its check takes for a yes.
CF="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196"
CC="c99 -n32" CFLAGS="$CF" \
CPPFLAGS="-I$B/include" LDFLAGS="-L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --disable-dependency-tracking \
	--disable-Bsymbolic --disable-gtk-doc > $W/configure.log 2>&1 ||
	{ tail -30 $W/configure.log >&2; exit 1; }
gmake CFLAGS="$CF" > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`," \
	"`egrep -c 'Unrecognized option' $W/make.log || true` unknown options"
# the warnings of MIPSpro: their number and the first line of their text
perl -ne 'if ($w) { s/^\s+//; print "$c $_"; $w = 0 } if (/^(cc-\d+) c99: WARNING/) { $c = $1; $w = 1 }' $W/make.log |
	sort | uniq -c | sort -rn

# the tests, as tests/testctl runs them (its report needs diff -ur
# --exclude, which the diff of IRIX has not): each test program on each
# of its inputs (testN.css, testN.M.css), test6 alone, and the four
# scripts that run csslint; every output is compared with its reference.
# gmake check builds the programs but runs none (tests/Makefile.am has
# no TESTS), and some references are older than libcroco 0.6.13:
# - cr-num.c now writes the numbers with g_ascii_dtostr, 17 significant
#   digits (0.90000000000000002em, 1.3em), where the references have 3
#   decimals (0.900em, 1.300em): both sides are rounded to 3 decimals;
# - test2.1.css has "\83 tring", a hexadecimal escape of CSS 2: U+0083,
#   then "tring", written in UTF-8 (\302\203tring) as libcroco does; its
#   reference has "String", that of \53.
gmake CFLAGS="$CF" check > $W/check-build.log 2>&1 || { tail -20 $W/check-build.log >&2; exit 1; }
cd tests
mkdir -p $W/out $W/ref
LD_LIBRARYN32_PATH=`cd ../src/.libs && pwd`
export LD_LIBRARYN32_PATH
n=0
bad=
cmpref () {
	n=`expr $n + 1`
	case $1 in test2.1.css.out) FIX=1 ;; *) FIX= ;; esac
	FIX=$FIX perl -pe 's{(\d*\.\d+)}{sprintf "%.3f", $1}ge;
		s{"String"}{"\302\203tring"} if $ENV{FIX}' test-output-refs/$1 > $W/ref/$1
	perl -pe 's{(\d*\.\d+)}{sprintf "%.3f", $1}ge' $W/out/$1 > $W/out/$1.r
	if cmp -s $W/ref/$1 $W/out/$1.r; then :; else
		bad="$bad $1"
		echo "$1: differs from its reference:"
		diff $W/ref/$1 $W/out/$1.r | sed 10q
	fi
}
for p in test0 test1 test2 test3 test4 test5; do
	for i in `ls test-inputs | egrep "^$p[.0-9]+css\$"`; do
		./$p test-inputs/$i > $W/out/$i.out 2>&1 || echo "$p $i: rc $?"
		cmpref $i.out
	done
done
./test6 > $W/out/test6.out 2>&1 || echo "test6: rc $?"
cmpref test6.out
# the scripts read global-test-vars.sh, that configure writes in the top
# directory, and run ./csslint/.libs/csslint-0.6 from there; under bash:
# test-prop-ident.sh reads it without ./, which bash finds in the current
# directory
for s in test-prop-ident test-several-media test-unknown-at-rule test-unknown-at-rule2; do
	(cd .. && $B/bin/bash tests/$s.sh) > $W/out/$s.out 2>&1 || echo "$s: rc $?"
	cmpref $s.out
done
unset LD_LIBRARYN32_PATH
echo "tests: $n outputs compared, `echo $bad | wc -w` differ"
[ -z "$bad" ] || { echo "build.sh: the tests failed:$bad" >&2; exit 1; }
cd ..

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
cd $S$B
rm -f lib32/*.la
rm -rf share/gtk-doc
# csslint-0.6: libtool installed the program of csslint/.libs as it is,
# with the build directory in its run path (and no relink command in its
# wrapper): linked again by hand against the staged library, with
# /usr/brimbelle/lib32 as the only run path
c99 -n32 -mips4 -TARG:proc=r12000 -O2 -o bin/csslint-0.6 \
	$W/libcroco-$V/csslint/csslint_0_6-csslint.o -L$S$B/lib32 -L$B/lib32 \
	-lcroco-0.6 -lglib-2.0 -lintl -lxml2 -Wl,-rpath,$B/lib32
/usr/bin/strip bin/csslint-0.6
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in `find . -type f -print | sort`; do
	case "`file $f`" in *ELF*) ;; *) continue ;; esac
	echo "$f:" `elfdump -L $f | egrep 'SONAME|NEEDED|RPATH' | awk '{print $3}'`
	case "`elfdump -L $f | egrep RPATH || true`" in
	*build*|*stage*) echo "build.sh: $f: bad run path" >&2; exit 1 ;;
	esac
done
# no path of /usr/local, Nekoware or the build in the files. MIPSpro
# writes DWARF (.debug_info, .debug_line) even without -g, which names
# the directory of compilation of each object: the shared objects and
# programs are checked as gendist ships them, stripped (strip -f); the
# static library keeps it (as libxml2.a), the directories of $W only.
for f in `find . -type f -print`; do
	g=$f; x="^ld32::"
	case "`file $f`" in
	*ELF*) cp $f $W/strip.tmp; /usr/bin/strip -f $W/strip.tmp; g=$W/strip.tmp ;;
	*) case $f in *.a) x="^ld32::|^$W/" ;; esac ;;
	esac
	if /usr/bin/strings -a $g | egrep -v "$x" | egrep "/usr/(local|nekoware)|$D/" > $W/paths.txt; then
		echo "build.sh: $f:" >&2; sort -u $W/paths.txt | sed 5q >&2; exit 1
	fi
done
sh $D/tools/symcheck.sh $S > $W/sym.list ||
	{ echo "build.sh: symbols that no library defines:" >&2; cat $W/sym.list >&2; exit 1; }
head -1 bin/croco-0.6-config
echo "libcroco-0.6.pc: `sed -n 's/^Requires: //p' lib32/pkgconfig/libcroco-0.6.pc`"

# a program built by gcc on the staged library built by MIPSpro: a style
# sheet parsed into its object model, a selector and a declaration read
# back, and named colours looked up (the bsearch of cr-rgb.c)
cat > $W/abi.c <<'EOC'
#include <stdio.h>
#include <string.h>
#include <libcroco/libcroco.h>

int
main (void)
{
	static const char css[] =
		"a.link:hover { color: navy; margin-left: 2em }\n"
		"@media print { p { font-size: 10pt } }\n";
	CRStyleSheet *sheet = NULL;
	CRStatement *st;
	CRRgb rgb;
	guchar *s;
	int ok = 1;

	if (cr_om_parser_simply_parse_buf ((const guchar *) css, strlen (css),
			CR_UTF_8, &sheet) != CR_OK || sheet == NULL) {
		printf ("libcroco: FAILED (parse)\n");
		return 1;
	}
	printf ("%d statements\n", cr_stylesheet_nr_rules (sheet));
	st = cr_stylesheet_statement_get_from_list (sheet, 0);
	s = cr_statement_to_string (st, 0);
	printf ("first: %s\n", s);
	if (s == NULL || strstr ((char *) s, "a.link:hover") == NULL ||
	    strstr ((char *) s, "margin-left") == NULL ||
	    strstr ((char *) s, "2em") == NULL)
		ok = 0;
	g_free (s);
	if (cr_stylesheet_nr_rules (sheet) != 2)
		ok = 0;
	cr_rgb_set_from_name (&rgb, (const guchar *) "navy");
	printf ("navy: %lu %lu %lu\n", rgb.red, rgb.green, rgb.blue);
	if (rgb.red != 0 || rgb.green != 0 || rgb.blue != 128)
		ok = 0;
	if (cr_rgb_set_from_name (&rgb, (const guchar *) "nosuchcolour") == CR_OK)
		ok = 0;
	cr_stylesheet_destroy (sheet);
	printf ("libcroco %s: %s\n", LIBCROCO_VERSION, ok ? "ok" : "FAILED");
	return !ok;
}
EOC
$B/gcc-4.7/bin/gcc -mabi=n32 -mips4 -O2 -std=gnu99 -D_SGI_MP_SOURCE \
	-I$S$B/include/libcroco-0.6 `pkg-config --cflags glib-2.0 libxml-2.0` \
	-o $W/abi $W/abi.c -L$S$B/lib32 -L$B/lib32 -lcroco-0.6 -lxml2 -lglib-2.0 \
	-Wl,-rpath,$B/lib32
_RLDN32_ROOT=$S:/ $W/abi || { echo "build.sh: the ABI test failed" >&2; exit 1; }

mkdir -p src/brim_libcroco
cp $D/dl/libcroco-$V.tar.xz src/brim_libcroco/
find . \( -type f -o -type l \) -print | sort | egrep -v '/include/'
echo "`find include -type f -print | wc -l` headers"
