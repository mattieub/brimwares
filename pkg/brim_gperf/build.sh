#!/bin/sh
# build.sh: build GNU gperf 3.3 for brim_gperf with gcc and g++ 4.7
# (brim_gcc), brim_bash and brim_gmake, and install it in
# stage/brim_gperf. The check program is built with MIPSpro c99.
# CHECK=1 also runs the test suite (results in build/gperf/check.log).
set -e
V=3.3
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) write their
# temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_gperf
S=$D/stage/brim_gperf
B=/usr/brimbelle
W=$D/build/gperf
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/gperf-$V.tar.gz | tar xf -
cd gperf-$V

# gcc and g++ 4.7 of brim_gcc, not MIPSpro: the headers that gnulib
#   makes (c++defs.h, assert.h), which every C++ file of gperf includes,
#   use variadic macros, which MIPSpro 7.4 has in c99 mode only, not in
#   CC (CC(1); "An identifier is expected"). The C part (gnulib) too:
#   configure checks those headers with the C compiler.
# -static-libstdc++ -static-libgcc: gperf needs no library of brim_gcc
#   at run time.
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   program.
# -Werror=implicit-function-declaration: as -diag_error 1196 for
#   MIPSpro.
# -mips4 -mtune=r12000: any MIPS IV system, scheduled for the R12000.
G=$B/gcc-4.7/bin
O="-mips4 -mtune=r12000 -O2 -D_SGI_MP_SOURCE"
CC="$G/gcc -mabi=n32" CFLAGS="$O -Werror=implicit-function-declaration" \
CXX="$G/g++ -mabi=n32" CXXFLAGS="$O" \
LDFLAGS="-static-libstdc++ -static-libgcc" \
bash ./configure --prefix=$B --disable-dependency-tracking
egrep '^(CC|CXX|CFLAGS|CXXFLAGS|LDFLAGS) =' src/Makefile
gmake

if [ -n "$CHECK" ]; then
	if gmake check > $W/check.log 2>&1; then r=PASS; else r=FAIL; fi
	echo "$r: gmake check" | tee -a $W/check.log
fi

rm -rf $S
gmake install DESTDIR=$S
cd $S$B
rm -rf share/info share/doc
/usr/bin/strip bin/gperf
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
# the installed gperf: a perfect hash for a few keywords, compiled and run
(
cd $W
printf '%%{\n#include <string.h>\n%%}\n%%%%\nif\nelse\nwhile\nfor\nreturn\n%%%%\n' > kw.gperf
$S$B/bin/gperf -L ANSI-C kw.gperf > kw.c 2> kw.err || {
	echo "build.sh: gperf:" >&2; cat kw.err >&2; exit 1; }
cat >> kw.c <<'EOC'
#include <stdio.h>
#include <string.h>
int main (void)
{
	static char const *const in[] = { "if", "else", "while", "for",
		"return", "goto", "elsewhere", "" };
	static int const want[] = { 1, 1, 1, 1, 1, 0, 0, 0 };
	int i, bad = 0;
	for (i = 0; i < 8; i++)
		if ((in_word_set (in[i], strlen (in[i])) != 0) != want[i])
			printf ("wrong: \"%s\"\n", in[i]), bad = 1;
	if (! bad)
		puts ("gperf: keywords found, others rejected");
	return bad;
}
EOC
c99 -n32 -diag_error 1196 -o kw kw.c
./kw > kw.out 2>&1 || { echo "build.sh: kw:" >&2; cat kw.out >&2; exit 1; }
cat kw.out
)	# no "|| exit 1": it would turn off set -e in the subshell
elfdump -Dl bin/gperf | egrep 'lib'
if elfdump -Dl bin/gperf | egrep 'libstdc|libgcc' > /dev/null; then
	echo "build.sh: gperf needs a library of brim_gcc" >&2; exit 1
fi
mkdir -p src/brim_gperf
cp $D/dl/gperf-$V.tar.gz src/brim_gperf/
