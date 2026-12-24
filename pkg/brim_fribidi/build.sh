#!/bin/sh
# build.sh: build GNU FriBidi 1.0.18 for brim_fribidi with MIPSpro,
# brim_bash and brim_gmake, install it in stage/brim_fribidi, check it,
# and run its tests.
set -e
V=1.0.18
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) and the tests write their temporary
# files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_fribidi
S=$D/stage/brim_fribidi
B=/usr/brimbelle
W=$D/build/fribidi
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/fribidi-$V.tar.xz | tar xf -
cd fribidi-$V
# The IRIX patch, for the tests only: test/run.tests compares the output
# of fribidi with the expected one by "diff -U 0"; the diff of IRIX has no
# -U, and only the status of diff is used.
patch -p1 -s < $K/fribidi-$V-irix.patch
if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library.
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# -Wl,-rpath: the run path of the library and of the test programs of
#   configure (-Wl,: libtool takes a bare -rpath for its own).
# The man pages (fribidi.1, and those of the library made by c2man) are
#   in the archive.
CC="c99 -n32" CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196" \
LDFLAGS="-L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --disable-dependency-tracking \
	--enable-shared --enable-static > $W/configure.log 2>&1 ||
	{ tail -30 $W/configure.log >&2; exit 1; }
# bin/fribidi.1 would be remade by help2man, which brimbelle has not, from
# the program just built: the one of the archive is kept (the pattern rule
# loses its prerequisite)
perl -pi -e 's/^%\.1: %$/%.1:/' bin/Makefile
grep '^%\.1:$' bin/Makefile > /dev/null ||
	{ echo "build.sh: bin/Makefile: no rule for the man page" >&2; exit 1; }
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`"

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
# fribidi (the program): libtool cannot relink programs against
# libraries in DESTDIR on IRIX, and installs its wrapper script; link it
# by hand against the staged library, as libtool would, with
# /usr/brimbelle/lib32 as its only run path.
if file $S$B/bin/fribidi | egrep 'script' > /dev/null; then
	c99 -n32 -mips4 -O2 -o $S$B/bin/fribidi bin/fribidi-main.o bin/getopt.o \
		bin/getopt1.o -L$S$B/lib32 -lfribidi -Wl,-rpath,$B/lib32
fi
/usr/bin/strip $S$B/bin/fribidi
cd $S$B
rm -f lib32/*.la
file bin/* lib32/libfribidi.so.*.*
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in lib32/libfribidi.so.*.* bin/fribidi; do
	echo "$f:" `elfdump -L $f | egrep 'SONAME|NEEDED|RPATH' | awk '{print $3}'`
	case "`elfdump -L $f | egrep RPATH || true`" in
	*build*|*stage*) echo "build.sh: $f: bad run path" >&2; exit 1 ;;
	esac
done
for f in `find . -type f -print`; do
	# (ld32 records its command line, -L paths included, in each binary:
	# not a dependency; mkdist skips it too)
	# (the objects of the static library name the directory where MIPSpro
	# compiled them: not a dependency either)
	case $f in
	*.a) p="/usr/(local|nekoware)" ;;
	*) p="/usr/(local|nekoware)|$D/" ;;
	esac
	if strings $f | egrep -v "^ld32::" | egrep "$p" > $W/paths.txt; then
		echo "build.sh: $f:" >&2; sort -u $W/paths.txt | sed 5q >&2; exit 1
	fi
done
sed -n '/^Libs/p;/^Cflags/p;/^Requires/p' lib32/pkgconfig/fribidi.pc

# the staged program on the staged library: a line of Hebrew in a
# left-to-right paragraph, in its visual order (fribidi reverses the
# Hebrew and keeps the digits), and with --ltov
(
_RLDN32_ROOT=$S:/
export _RLDN32_ROOT
printf 'abc \327\251\327\234\327\225\327\235 123 def\n' > $W/he.txt
./bin/fribidi --charset UTF-8 --nopad --ltr $W/he.txt > $W/he.out
od -c $W/he.out | sed 3q
r=`cat $W/he.out`
case "$r" in
"abc 123 "*) ;;
*) echo "build.sh: fribidi gave: $r" >&2; exit 1 ;;
esac
./bin/fribidi --version | sed 1q
)	# no "|| exit 1": it would turn off set -e in the subshell
# the ABI between gcc and MIPSpro: pango, built by gcc, calls this library
# built by MIPSpro
cat > $W/abi.c <<'EOC'
#include <stdio.h>
#include <fribidi.h>

int
main (void)
{
	/* "abc " then shin, lamed, vav, mem */
	static const char in[] = "abc \327\251\327\234\327\225\327\235";
	FriBidiChar u[32], v[32];
	FriBidiStrIndex n;
	FriBidiParType base = FRIBIDI_PAR_ON;
	FriBidiLevel lev[32];
	int bad = 0;

	n = fribidi_charset_to_unicode (FRIBIDI_CHAR_SET_UTF8, in, sizeof in - 1, u);
	if (n != 8)
		bad |= 1;
	if (!fribidi_log2vis (u, n, &base, v, NULL, NULL, lev))
		bad |= 2;
	/* LTR paragraph (abc first), the Hebrew word reversed, level 1 */
	if (base != FRIBIDI_PAR_LTR || v[4] != 0x05dd || v[7] != 0x05e9 ||
	    lev[0] != 0 || lev[5] != 1)
		bad |= 4;
	printf ("fribidi %s: n %d, base %s, v[4] %04x, levels %d %d: %s\n",
		FRIBIDI_VERSION, (int) n,
		base == FRIBIDI_PAR_LTR ? "ltr" : "rtl", (unsigned) v[4],
		lev[0], lev[5], bad ? "FAILED" : "ok");
	return bad;
}
EOC
$B/gcc-4.7/bin/gcc -mabi=n32 -mips4 -O2 -I$S$B/include/fribidi \
	-o $W/abi $W/abi.c -L$S$B/lib32 -lfribidi -Wl,-rpath,$B/lib32
_RLDN32_ROOT=$S:/ $W/abi || { echo "build.sh: the ABI test failed" >&2; exit 1; }

# the tests: the files of test/ (fribidi on each, compared with the
# expected output) and the conformance tests of Unicode (BidiTest.txt
# and BidiCharacterTest.txt of Unicode 16)
cd $W/fribidi-$V
# _XPG=1: test/unicode-conformance/run.tests chooses its program with
# $(basename ...), which the /bin/sh of IRIX (a ksh) expands only with
# it; without it both files went to BidiCharacterTest
_XPG=1 gmake check > $W/check.log 2>&1 && r=0 || r=$?
egrep "^(# )?(TOTAL|PASS|FAIL|XFAIL|ERROR|SKIP):|^(PASS|FAIL|ERROR): " $W/check.log | sort | uniq -c | sed 20q
if [ $r != 0 ]; then echo "build.sh: gmake check failed" >&2; exit 1; fi

cd $S$B
mkdir -p src/brim_fribidi
cp $D/dl/fribidi-$V.tar.xz $K/fribidi-$V-irix.patch src/brim_fribidi/
find . \( -type f -o -type l \) -print | sort | egrep -v '/include/'
echo "`find include -type f -print | wc -l` headers"
