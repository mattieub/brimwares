#!/bin/sh
# build.sh: build utf8proc 2.12.0 for brim_utf8proc with MIPSpro and
# brim_gmake, and install it in stage/brim_utf8proc.
# CHECK=1 also runs the tests (results in build/utf8proc/check.log): they
# need the Unicode 18.0.0 test data, dl/ucd-18.0.0-tests.tar.gz
# (NormalizationTest.txt, auxiliary/GraphemeBreakTest.txt and
# DerivedCoreProperties.txt from https://www.unicode.org/Public/18.0.0/).
set -e
V=2.12.0
ABI=3.3.0
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_utf8proc
S=$D/stage/brim_utf8proc
B=/usr/brimbelle
W=$D/build/utf8proc
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/utf8proc-$V.tar.gz | tar xf -
cd utf8proc-$V
# %zd and %zu, unknown to the IRIX printf, in the test programs only
# (normtest crashed); the library has none
patch -p1 -s < $K/utf8proc-$V-irix.patch
find . -name '*.orig' -print | xargs rm -f

# The Makefile's flags are gcc's (-fPIC, -std=c99, warnings); MIPSpro code
# is position-independent by default. The shared library is linked by
# hand: the Makefile passes -Wl,-soname, which the IRIX ld does not know.
CF="-n32 -mips4 -O2 -diag_error 1035,1196 -woff 3970"
gmake CC=c99 CFLAGS="$CF" PICFLAG= C99FLAG= WCFLAGS= libutf8proc.a
c99 -n32 -shared -soname libutf8proc.so.3 -o libutf8proc.so.$ABI utf8proc.o
ln -s libutf8proc.so.$ABI libutf8proc.so.3
ln -s libutf8proc.so.$ABI libutf8proc.so

if [ -n "$CHECK" ]; then
	(cd data && gzip -dc $D/dl/ucd-18.0.0-tests.tar.gz | tar xf -
	# data/Makefile extracts these with Julia
	for p in Uppercase Lowercase; do
		perl -0777 -ne \
		    "print \$1 if /(# Derived Property: $p.*?# Total code points:)/s" \
		    DerivedCoreProperties.txt > $p.txt
	done)
	T="normtest graphemetest charwidth misc valid iterate case iscase custom
	    maxdecomposition"
	gmake CC=c99 CFLAGS="$CF" PICFLAG= C99FLAG= WCFLAGS= test/tests.o
	for t in $T printproperty; do
		gmake CC=c99 CFLAGS="$CF" PICFLAG= C99FLAG= WCFLAGS= test/$t
	done
	# the tests are linked with utf8proc.o; check the shared library too
	c99 -n32 -o test/normtest-so test/normtest.c test/tests.o \
		-L. -lutf8proc -rpath `pwd`
	(
	for c in "normtest data/NormalizationTest.txt" \
	    "normtest-so data/NormalizationTest.txt" \
	    "graphemetest data/GraphemeBreakTest.txt" charwidth misc valid \
	    iterate case "iscase data/Lowercase.txt data/Uppercase.txt" \
	    custom maxdecomposition; do
		echo "== $c"
		if ./test/$c > $W/out.txt 2>&1; then r=ok; else r="FAILED $?"; fi
		tail -2 $W/out.txt
		echo "== $c: $r"
	done
	elfdump -Dl test/normtest-so | grep utf8proc
	) > $W/check.log 2>&1 || true
	rm -f $W/out.txt
	grep '^== .*: ' $W/check.log
fi

rm -rf $S
mkdir -p $S$B/include $S$B/lib32/pkgconfig
cp utf8proc.h $S$B/include/
cp libutf8proc.a libutf8proc.so.$ABI $S$B/lib32/
chmod 644 $S$B/include/utf8proc.h $S$B/lib32/libutf8proc.a
chmod 755 $S$B/lib32/libutf8proc.so.$ABI
cd $S$B/lib32
ln -s libutf8proc.so.$ABI libutf8proc.so.3
ln -s libutf8proc.so.$ABI libutf8proc.so
# as the Makefile does (Version: is the ABI version, as upstream)
sed -e "s#PREFIX#$B#" -e 's#LIBDIR#lib32#' -e 's#INCLUDEDIR#include#' \
	-e "s#VERSION#$ABI#" $W/utf8proc-$V/libutf8proc.pc.in \
	> pkgconfig/libutf8proc.pc
chmod 644 pkgconfig/libutf8proc.pc
cd $S$B
mkdir -p src/brim_utf8proc
cp $D/dl/utf8proc-$V.tar.gz $K/utf8proc-$V-irix.patch src/brim_utf8proc/
