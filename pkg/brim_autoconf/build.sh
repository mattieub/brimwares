#!/bin/sh
# build.sh: build GNU Autoconf 2.73 for brim_autoconf (Perl and m4
# scripts: autoconf, autoheader, autom4te, autoreconf, autoscan,
# autoupdate, ifnames), against brim_perl and brim_m4, with brim_bash and
# brim_gmake, and install it in stage/brim_autoconf. Its test suite (gmake
# check: about 600 tests, which run autoconf and the configure scripts it
# makes with MIPSpro c99) runs unless NOCHECK=1: one test in six, or those
# of TESTS (their numbers, or "all").
set -e
V=2.73
D=${BRIM:-$HOME/brimbelle}
# the tests write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_autoconf
S=$D/stage/brim_autoconf
B=/usr/brimbelle
W=$D/build/autoconf
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/autoconf-$V.tar.xz | tar xf -
cd autoconf-$V
if [ -f $K/autoconf-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/autoconf-$V-irix.patch
	find . -name '*.orig' -print | xargs rm -f
fi

# PERL, M4: the programs written into the scripts (#! line, and the m4
#   that autom4te runs): those of brimbelle, by their full path.
# The C compiler of the tests: MIPSpro (c99 -n32), the compiler of most
#   brimbelle packages.
PERL=$B/bin/perl M4=$B/bin/m4 CC="c99 -n32" \
bash ./configure --prefix=$B > $W/configure.log 2>&1 || { tail -20 $W/configure.log >&2; exit 1; }
egrep '^checking for (GNU M4|Perl|perl)|^checking whether' $W/configure.log | sed 10q || true
gmake > $W/make.log 2>&1 || { tail -20 $W/make.log >&2; exit 1; }

if [ -z "$NOCHECK" ]; then
	# one test in six (about 100, an hour and more on the Octane), unless
	# TESTS gives their numbers ("all": every test); the summary at the end
	if [ -z "$TESTS" ]; then
		gmake tests/testsuite > /dev/null 2>&1 || true
		n=`bash tests/testsuite -l | egrep -c '^ *[0-9]+: ' || true`
		TESTS=`perl -e 'print join(" ", grep { $_ % 6 == 1 } 1 .. shift)' $n`
		echo "tests: `echo $TESTS | wc -w | tr -d ' '` of $n"
	fi
	if [ "$TESTS" = all ]; then TESTS=; fi
	gmake check TESTSUITEFLAGS="$TESTS" > $W/check.log 2>&1 || true
	perl -ne 'print if /^## -+ ##$/ .. 0' $W/check.log | egrep -v '^## -+ ##$' | sed 30q || true
	egrep '^ *[0-9]+: .*(FAILED|expected failure|skipped)' $W/check.log | sort | uniq -c | sed 40q || true
fi

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
cd $S$B
rm -rf share/info
# the scripts: perl and m4 of brimbelle, by their full path
for f in bin/*; do
	echo "$f: `sed 1q $f`"
done
# (the macros keep /usr/local: the default prefix of the configure scripts
# that autoconf makes)
if egrep -l '/usr/bin/perl|/usr/nekoware|'$D bin/* share/autoconf/autom4te.cfg; then
	echo "build.sh: a path of the build, of Nekoware or /usr/bin/perl" >&2; exit 1
fi
egrep -n "M4=|m4 'm4'|'/usr/brimbelle/bin/m4'" bin/autom4te share/autoconf/autom4te.cfg 2>/dev/null | sed 3q || true
autom4te_perllibdir=$S$B/share/autoconf $S$B/bin/autoconf --version | sed 1q

# a configure script made by the staged autoconf, and run
mkdir $W/try
cd $W/try
cat > configure.ac <<'EOF'
AC_INIT([brimtry], [1.0])
AC_CONFIG_HEADERS([config.h])
AC_PROG_CC
AC_CHECK_HEADERS([unistd.h sys/select.h])
AC_CHECK_FUNCS([strdup mkdtemp])
AC_C_BIGENDIAN
AC_CHECK_SIZEOF([long])
AC_OUTPUT
EOF
# the staged scripts find their files through these variables (the
# installed paths are written into them)
AUTOM4TE=$S$B/bin/autom4te
autom4te_perllibdir=$S$B/share/autoconf
AC_MACRODIR=$S$B/share/autoconf
trailer_m4=$S$B/share/autoconf/autoconf/trailer.m4
export AUTOM4TE autom4te_perllibdir AC_MACRODIR trailer_m4
$S$B/bin/autoconf -B $S$B/share/autoconf
$S$B/bin/autoheader -B $S$B/share/autoconf
unset AUTOM4TE autom4te_perllibdir AC_MACRODIR trailer_m4
CC="c99 -n32" ./configure > configure.out 2>&1
egrep 'HAVE_UNISTD_H|HAVE_SYS_SELECT_H|HAVE_STRDUP|HAVE_MKDTEMP|WORDS_BIGENDIAN|SIZEOF_LONG' config.h

cd $S$B
mkdir -p src/brim_autoconf
cp $D/dl/autoconf-$V.tar.xz src/brim_autoconf/
if [ -f $K/autoconf-$V-irix.patch ]; then cp $K/autoconf-$V-irix.patch src/brim_autoconf/; fi
cd $S
find . \( -type f -o -type l \) -print | sort | sed 60q
