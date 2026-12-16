#!/bin/sh
# build.sh: build GNU bison 3.8.2 for brim_bison with MIPSpro, brim_bash
# and brim_gmake, and install it in stage/brim_bison. Nothing of Nekoware.
# bison runs GNU m4 (brim_m4) for its skeletons: /usr/brimbelle/bin/m4
# must be installed to build it (configure runs it, and records its path).
# CHECK=1 also runs the test suite (C++ parsers with the brimbelle g++).
set -e
V=3.8.2
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_bison
S=$D/stage/brim_bison
B=/usr/brimbelle
W=$D/build/bison
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/bison-$V.tar.gz | tar xf -
cd bison-$V
# The IRIX patch:
# - etc/bench.pl.in: a 9818-character line, too long for the IRIX awk that
#   config.status uses, made by perl code instead;
# - data/skeletons/yacc.c: with YYSTACK_USE_ALLOCA, the parsers include
#   <alloca.h> on IRIX (alloca is only a compiler builtin there).
# The IRIX patch command cannot read the long line either: git apply
# (brim_git), with GIT_CEILING_DIRECTORIES so that it does not take the
# build tree for a part of the brimbelle repository (it would then skip
# the files).
GIT_CEILING_DIRECTORIES=$D/build git apply $K/bison-$V-irix.patch

# M4: the GNU m4 bison runs; its path is built in (the M4 environment
#   variable overrides it).
# --disable-yacc: no yacc script nor liby.a, which would hide the IRIX
#   yacc and liby.a for the users who put /usr/brimbelle/bin first.
# --disable-threads: bison is single-threaded; no libpthread.
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle object.
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# CXX: only for the tests (C++ parsers); MIPSpro CC is too old for them.
# -n32 is in CC, not in LDFLAGS: LDFLAGS also goes to g++, which refuses it
# (configure then took g++ for broken and skipped every C++ test).
# GNU libiconv (brim_libiconv) is found in the prefix and used, with an
# RPATH to /usr/brimbelle/lib32.
CC="c99 -n32" CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196" \
CXX="$B/gcc-4.7/bin/g++ -mabi=n32" CXXFLAGS="-O2" \
M4=$B/bin/m4 \
bash ./configure --prefix=$B --disable-nls --disable-dependency-tracking \
	--disable-yacc --disable-threads
# The test suite writes __attribute__((__unused__)) in its own location
# printer (tests/local.at), which MIPSpro rejects (the parsers bison writes
# use YY_ATTRIBUTE_UNUSED, empty but for gcc): tests only.
echo 'CPPFLAGS="$CPPFLAGS -D__attribute__(x)="' >> tests/atlocal
gmake
# MIPSpro bug 4 (brimbelle tools/mipspro): at -O2, a structure passed by
# value from *pointer in a static function, split between the argument
# registers and the stack, gets garbage in its part on the stack. The
# static handle_* functions of src/parse-gram.c pass "*loc" so to
# duplicate_directive: the end column of the location of a duplicate
# %file-prefix, %name-prefix or %yacc was an address (tests 64 and 66).
# parse-gram.c is compiled at -O1, and bison linked again.
rm -f src/bison-parse-gram.o
gmake src/bison-parse-gram.o \
	CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O1 -D_SGI_MP_SOURCE -diag_error 1035,1196"
gmake

if [ -n "$CHECK" ]; then
	gmake check > $W/check.log 2>&1 || true
	egrep '^# (TOTAL|PASS|SKIP|XFAIL|FAIL|XPASS|ERROR)|^(FAIL|ERROR|XPASS):|^[0-9]+ tests|tests? (were|was) (successful|skipped)|unexpectedly|^Failed tests' $W/check.log || true
fi

rm -rf $S
gmake install DESTDIR=$S
cd $S$B
rm -rf share/info share/doc
/usr/bin/strip bin/bison
# the locations of a duplicate directive whose value is on the next line
# (MIPSpro bug 4, above)
printf '%%token A\n%%file-prefix "a"\n%%file-prefix\n"b"\n%%%%\ns: A;\n' > $W/loc.y
r=`cd $W && BISON_PKGDATADIR=$S$B/share/bison $S$B/bin/bison -o loc.c loc.y 2>&1` || true
case "$r" in
*"loc.y:3.1-4.3: warning: duplicate directive"*) ;;
*) echo "build.sh: wrong location: $r" >&2; exit 1 ;;
esac
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
mkdir -p src/brim_bison
cp $D/dl/bison-$V.tar.gz $K/bison-$V-irix.patch src/brim_bison/
