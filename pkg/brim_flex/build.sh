#!/bin/sh
# build.sh: build flex 2.7.22 for brim_flex with MIPSpro, brim_bash and
# brim_gmake, and install it in stage/brim_flex. Nothing of Nekoware.
# flex runs GNU m4 (brim_m4) on its skeleton: /usr/brimbelle/bin/m4 must
# be installed to build it (configure records its path); its tests need
# bison (brim_bison) too.
# CHECK=1 also runs the test suite.
set -e
V=2.7.22
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_flex
S=$D/stage/brim_flex
B=/usr/brimbelle
W=$D/build/flex
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/flex-$V.tar.gz | tar xf -
cd flex-$V
# %zu, which the IRIX printf does not know, in an error message; the C99
# skeleton calls yywrap() in yyinput() before declaring it
patch -p1 -s < $K/flex-$V-irix.patch
find . -name '*.orig' -print | xargs rm -f

# M4: the GNU m4 flex runs; its path is built in (the M4 environment
#   variable overrides it).
# YACC: bison, for the tests that pair a scanner with a bison parser (the
#   IRIX yacc cannot build them).
# --disable-shared: libfl (yywrap and main for scanners) as libfl.a only:
#   the programs that link it need nothing at run time.
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle object.
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# CXX: only for the tests of C++ scanners; MIPSpro CC is too old for
#   them. -n32 is in CC, not in LDFLAGS, which g++ gets too and refuses.
CC="c99 -n32" CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196" \
CC_FOR_BUILD="c99 -n32" \
CXX="$B/gcc-4.7/bin/g++ -mabi=n32" CXXFLAGS="-O2" \
M4=$B/bin/m4 YACC="$B/bin/bison -y" \
bash ./configure --prefix=$B --libdir=$B/lib32 --disable-nls \
	--disable-dependency-tracking --disable-shared --enable-static
# tests/Makefile: two tests build their scanner with gcc options that
# MIPSpro refuses (the build of the tests stopped there): the same checks
# with the MIPSpro diagnostics made errors. -Werror=unused-variable:
# 1174 (variable declared but never referenced); -Werror=overflow: 1061
# (integer operation out of range) and 1069 (conversion truncated).
sed -e 's/-Werror=unused-variable/-diag_error 1174/' \
	-e 's/-Werror=overflow/-diag_error 1061,1069/' tests/Makefile > tests/Makefile.new
mv tests/Makefile.new tests/Makefile
egrep -n 'diag_error 1174|diag_error 1061' tests/Makefile
# tests/cxx_yyinput_eof.ll: nullptr, which g++ 4.7 knows only with
# -std=c++11 (the build of the tests stopped there). The C++ skeleton and
# the other C++ tests are C++98: 0 keeps this test so too.
sed 's/std::istream none(nullptr);/std::istream none(0);/' \
	tests/cxx_yyinput_eof.ll > tests/cxx_yyinput_eof.ll.new
mv tests/cxx_yyinput_eof.ll.new tests/cxx_yyinput_eof.ll
egrep -n 'none\(0\)' tests/cxx_yyinput_eof.ll
# tests/test-yydecl-gen.sh writes the test-yydecl-*.sh scripts, which
# use $((...)), unknown to the IRIX /bin/sh, and a file in /tmp: bash,
# and the file in TMPDIR (the build tree)
sed -e '7s|^#! /bin/sh$|#! /usr/brimbelle/bin/bash|' \
	-e 's|/tmp/td|\\${TMPDIR:-/tmp}/td|g' \
	tests/test-yydecl-gen.sh > tests/test-yydecl-gen.sh.new
mv tests/test-yydecl-gen.sh.new tests/test-yydecl-gen.sh
chmod 755 tests/test-yydecl-gen.sh
egrep -n 'bash|TMPDIR' tests/test-yydecl-gen.sh
# 12 test scripts make their work directory with mktemp -d, which IRIX
# lacks: a small one in build/flex/bin, for the tests only
mkdir -p $W/bin
cat > $W/bin/mktemp <<'EOM'
#!/bin/sh
# mktemp -d TEMPLATE, for the tests of flex (IRIX has no mktemp)
if [ $# -ne 2 ] || [ "$1" != -d ]; then
	echo "mktemp: only mktemp -d TEMPLATE" >&2; exit 1
fi
base=`echo "$2" | sed 's/X*$//'`
n=0
while [ $n -lt 100 ]; do
	d=$base$$.$n
	if [ ! -d "$d" ] && [ ! -f "$d" ] && mkdir -m 700 "$d"; then
		echo "$d"; exit 0
	fi
	n=`expr $n + 1`
done
echo "mktemp: cannot make a directory from $2" >&2
exit 1
EOM
chmod 755 $W/bin/mktemp
gmake

if [ -n "$CHECK" ]; then
	# (a TMPDIR of their own: two scripts leave their work directory)
	mkdir -p $W/tmp
	PATH=$W/bin:$PATH TMPDIR=$W/tmp gmake check > $W/check.log 2>&1 || true
	rm -rf $W/tmp
	if egrep '^# TOTAL' $W/check.log > /dev/null; then
		egrep '^# (TOTAL|PASS|SKIP|XFAIL|FAIL|XPASS|ERROR)|^(FAIL|ERROR|XPASS):' $W/check.log || true
	else
		echo "build.sh: the tests did not run:" >&2
		egrep 'ERROR|error:|Error [0-9]' $W/check.log | sed 8q >&2
	fi
fi

rm -rf $S
gmake install DESTDIR=$S
cd $S$B
rm -rf share/info share/doc lib32/*.la
/usr/bin/strip bin/flex
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi

# the installed flex (and brim_m4, its built-in m4): a classic C scanner
# linked with libfl.a (its main() and yywrap()), a reentrant C99 scanner
# built with implicit declarations as errors, and a C++ scanner against
# the installed FlexLexer.h; each counts the words of the same input
(
T=$W/inst
rm -rf $T
mkdir $T
cd $T
printf 'un deux trois\nquatre  cinq\n' > in.txt
printf '%%{\nint n;\n%%}\n%%%%\n[a-z]+\tn++;\n.|\\n\t;\n<<EOF>>\t{ printf("%%d\\n", n); return 0; }\n%%%%\n' > c.l
$S$B/bin/flex -o c.c c.l
c99 -n32 -diag_error 1196 -o c c.c -L$S$B/lib32 -lfl
# (its own yywrap, and yyinput kept: yyinput calls yywrap, see the patch)
printf '%%option emit="c99" nomain nounput\n%%{\nstatic int n;\n%%}\n%%%%\n[a-z]+\tn++;\n.|\\n\t;\n%%%%\nint yywrap (yyscan_t yyscanner) { return 1; }\nint main (void) {\n\tyyscan_t s;\n\tyylex_init (&s);\n\tyylex (s);\n\tyylex_destroy (s);\n\tprintf ("%%d\\n", n);\n\treturn 0;\n}\n' > c99.l
$S$B/bin/flex -o c99.c c99.l
c99 -n32 -diag_error 1196 -o c99 c99.c
printf '%%option c++ noyywrap\n%%{\nstatic int n;\n%%}\n%%%%\n[a-z]+\tn++;\n.|\\n\t;\n%%%%\nint main () {\n\tyyFlexLexer l;\n\twhile (l.yylex ()) ;\n\tprintf ("%%d\\n", n);\n\treturn 0;\n}\n' > cxx.l
$S$B/bin/flex++ -o cxx.cc cxx.l
$B/gcc-4.7/bin/g++ -mabi=n32 -I$S$B/include -o cxx cxx.cc
for p in c c99 cxx; do
	./$p < in.txt > $p.out
	if [ "`cat $p.out`" != 5 ]; then
		echo "build.sh: $p scanner: `cat $p.out` words, not 5" >&2; exit 1
	fi
done
echo "installed flex: C, C99 and C++ scanners count 5 words"
)	# no "|| exit 1": it would turn off set -e in the subshell
mkdir -p src/brim_flex
cp $D/dl/flex-$V.tar.gz $K/flex-$V-irix.patch src/brim_flex/
