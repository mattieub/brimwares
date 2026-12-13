#!/bin/sh
# build.sh: build PCRE2 10.49 for brim_pcre2 with MIPSpro, brim_bash and
# brim_gmake, and install it in stage/brim_pcre2.
# CHECK=1 also runs the test suite (results in build/pcre2/check.log).
set -e
V=10.49
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_pcre2
S=$D/stage/brim_pcre2
B=/usr/brimbelle
W=$D/build/pcre2
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/pcre2-$V.tar.gz | tar xf -
cd pcre2-$V

# --disable-percent-zt: the IRIX printf knows neither %zu nor %td
# (pcre2test and pcre2grep wrote gigabytes of spaces and crashed, in
# Mattieu's notes); PCRE2 then uses %lu and %ld. No JIT (sljit has no
# MIPS n32 support).
# cc-3970 (pointer converted to an integer of the same size) is harmless
# in n32.
CC=c99 CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -diag_error 1035,1196 -woff 3970" \
LDFLAGS=-n32 bash ./configure --prefix=$B --libdir=$B/lib32 \
	--disable-dependency-tracking --disable-percent-zt --disable-jit \
	--disable-pcre2grep-libz --disable-pcre2grep-libbz2 \
	--disable-pcre2test-libreadline
gmake

if [ -n "$CHECK" ]; then
	gmake check > $W/check.log 2>&1 || true
	# RunGrepTest stops at its first failing group. With /bin/sh, test
	# 126 fails (the IRIX sh printf stops at \0), and test 150 has one
	# more line: the IRIX libc writes "SetLocale : Error 0" for a bad
	# locale. Run it again with bash and that line expected, to reach
	# the other groups (UTF-8, newlines, callouts).
	cp testdata/grepoutput $W/grepoutput.orig
	perl -0pi -e 's/(-{28} Test 150 -{29}\n)(pcre2grep: Failed to set locale)/$1SetLocale : Error 0\n$2/' \
		testdata/grepoutput
	echo "== RunGrepTest with bash, IRIX setlocale message expected" \
		>> $W/check.log
	if bash ./RunGrepTest >> $W/check.log 2>&1; then r=PASS; else r=FAIL; fi
	echo "$r: RunGrepTest (bash, IRIX setlocale message)" >> $W/check.log
	cp $W/grepoutput.orig testdata/grepoutput
	egrep '^(PASS|FAIL|SKIP|XFAIL|ERROR):|^# |^Testing|^Test [0-9]|^\*\*' \
		$W/check.log || true
fi

rm -rf $S
gmake install DESTDIR=$S
# libtool cannot relink programs against libraries in DESTDIR on IRIX: it
# installed its wrapper scripts (and the binaries in .libs have the build
# directory in their rpath). Link them by hand against the staged
# libraries, with /usr/brimbelle/lib32 as the only rpath.
c99 -n32 -o $S$B/bin/pcre2grep src/pcre2grep-pcre2grep.o \
	-L$S$B/lib32 -lpcre2-8 -rpath $B/lib32
c99 -n32 -o $S$B/bin/pcre2test src/pcre2test-pcre2test.o \
	-L$S$B/lib32 -lpcre2-posix -lpcre2-8 -rpath $B/lib32
if [ -n "$CHECK" ]; then
	# the installed programs against the staged libraries
	(
	LD_LIBRARYN32_PATH=$S$B/lib32
	export LD_LIBRARYN32_PATH
	cp testdata/testbtables .
	for n in 1 2 4 5; do
		$S$B/bin/pcre2test -q testdata/testinput$n $W/out$n > /dev/null 2>&1
		# as RunTest does for test 2
		[ $n != 2 ] || $S$B/bin/pcre2test -q \
		    -error -80,-62,-2,-1,0,100,101,191,300 >> $W/out$n
		if cmp -s testdata/testoutput$n $W/out$n; then r=PASS; else r=FAIL; fi
		echo "$r: installed pcre2test, testinput$n"
	done
	r=`echo 'abc 123' | $S$B/bin/pcre2grep -o '[0-9]+'`
	if [ "$r" = 123 ]; then r=PASS; else r=FAIL; fi
	echo "$r: installed pcre2grep"
	elfdump -L $S$B/bin/pcre2test | egrep 'RPATH|NEEDED'
	) >> $W/check.log 2>&1
	rm -f $W/out?
	egrep '^(PASS|FAIL): installed|RPATH' $W/check.log || true
fi
cd $S$B
rm -f lib32/*.la
rm -rf share/doc
strip bin/pcre2grep bin/pcre2test
mkdir -p src/brim_pcre2
cp $D/dl/pcre2-$V.tar.gz src/brim_pcre2/
