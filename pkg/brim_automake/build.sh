#!/bin/sh
# build.sh: build GNU Automake 1.20 for brim_automake (Perl scripts:
# automake, aclocal), against brim_perl and brim_autoconf (installed, or
# its stage through tools/overlay.sh), with brim_bash and brim_gmake,
# and install it in stage/brim_automake. Its test suite has about 1400
# tests, days of work on an Octane: one test in ten runs (in the order
# of the list, so every part of the suite has some), unless NOCHECK=1;
# TESTS="t/a.sh t/b.sh" runs those.
set -e
V=1.20
D=${BRIM:-$HOME/brimbelle}
# the tests write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_automake
S=$D/stage/brim_automake
B=/usr/brimbelle
W=$D/build/automake
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
OVERLAY="brim_autoconf"
. $D/tools/overlay.sh

# the distcheck tests leave read-only trees (a failed one does not undo
# its chmod a-w); rm -rf of IRIX then fails, without a word (status 2).
# Directories only: chmod -R fails on the dangling links of the tests.
[ -d $W ] && find $W -type d ! -perm -0200 -exec chmod u+w {} \;
rm -rf $W
mkdir -p $W
# autoconf from its stage: its scripts name the installed paths of their
# files; these variables give them the overlay instead
case " $OVUSED " in
*" brim_autoconf "*)
	sed "s|$B/share/autoconf|$OV/share/autoconf|g" $OV/share/autoconf/autom4te.cfg > $W/autom4te.cfg
	AUTOM4TE=$OV/bin/autom4te
	autom4te_perllibdir=$OV/share/autoconf
	AC_MACRODIR=$OV/share/autoconf
	AUTOM4TE_CFG=$W/autom4te.cfg
	trailer_m4=$OV/share/autoconf/autoconf/trailer.m4
	export AUTOM4TE autom4te_perllibdir AC_MACRODIR AUTOM4TE_CFG trailer_m4
	;;
esac
autoconf --version | sed 1q

cd $W
xz -dc $D/dl/automake-$V.tar.xz | tar xf -
cd automake-$V
if [ -f $K/automake-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/automake-$V-irix.patch
	find . -name '*.orig' -print | xargs rm -f
fi

# PERL: the perl of brimbelle, by its full path, in the #! lines.
# The compilers of the tests: MIPSpro (c99 -n32, CC -n32), as most
#   brimbelle packages.
PERL=$B/bin/perl CC="c99 -n32" CXX="CC -n32" \
bash ./configure --prefix=$B > $W/configure.log 2>&1 || { tail -20 $W/configure.log >&2; exit 1; }
gmake > $W/make.log 2>&1 || { tail -20 $W/make.log >&2; exit 1; }

if [ -z "$NOCHECK" ]; then
	if [ -z "$TESTS" ]; then
		TESTS=`ls t/*.sh t/*.tap | awk 'NR % 10 == 1'`
	fi
	echo "tests: `echo $TESTS | wc -w | tr -d ' '` of `ls t/*.sh t/*.tap | wc -l | tr -d ' '`"
	# The make, yacc and lex of the tests: those brimbelle packages are
	# built with (gmake, bison, flex). By default the tests take the
	# first make, yacc and lex in PATH, which are IRIX's: its make does
	# not give $< its VPATH directory ("file does not exist: foo.c" in
	# every VPATH build), its lex knows no long options, and several
	# lex and yacc tests fail with them. MAKE too, for the configure
	# scripts of the tests: config.status makes the dependency files
	# with ${MAKE-make}, and the make of IRIX refuses some makefiles
	# that gmake takes (a recipe line indented with spaces).
	MAKE=gmake AM_TESTSUITE_MAKE=gmake AM_TESTSUITE_YACC="bison -y" AM_TESTSUITE_LEX=flex \
	gmake check TESTS="$TESTS" > $W/check.log 2>&1 || true
	egrep '^# (TOTAL|PASS|SKIP|XFAIL|FAIL|XPASS|ERROR):' $W/check.log || tail -20 $W/check.log
	egrep '^(FAIL|ERROR|XPASS):' $W/check.log || true
fi

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
cd $S$B
rm -rf share/info share/doc
for f in bin/*; do
	echo "$f: `sed 1q $f`"
done
if egrep -l "/usr/bin/perl|/usr/nekoware|$D" bin/* share/automake-*/Automake/Config.pm; then
	echo "build.sh: a path of the build, of Nekoware or /usr/bin/perl" >&2; exit 1
fi
$S$B/bin/automake --version | sed 1q

mkdir -p src/brim_automake
cp $D/dl/automake-$V.tar.xz src/brim_automake/
if [ -f $K/automake-$V-irix.patch ]; then cp $K/automake-$V-irix.patch src/brim_automake/; fi
cd $S
find . \( -type f -o -type l \) -print | sort | egrep -v '/(am|Automake)/' | sed 40q
echo "`find . -type f -print | wc -l | tr -d ' '` files"
