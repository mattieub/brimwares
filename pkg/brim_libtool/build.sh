#!/bin/sh
# build.sh: build GNU Libtool 2.6.2 for brim_libtool (libtool,
# libtoolize, the libltdl library of dlopen wrappers, the m4 macros),
# with MIPSpro (c99, CC; f77 and f90 for the tests), brim_bash and
# brim_gmake, against brim_autoconf and brim_automake (installed, or
# their stages through tools/overlay.sh), and install it in
# stage/brim_libtool. Its test suite (187 tests: shared and static
# libraries, C and C++, Fortran, dlopen, installs) runs unless
# NOCHECK=1: one test in three, or those of TESTS (their numbers, or
# "all"), never the tests "versioning" and "Run tests with low
# max_cmd_len" (see below).
set -e
V=2.6.2
D=${BRIM:-$HOME/brimbelle}
# the compilers and the tests write their temporary files in TMPDIR:
# keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libtool
S=$D/stage/brim_libtool
B=/usr/brimbelle
W=$D/build/libtool
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
OVERLAY="brim_autoconf brim_automake"
. $D/tools/overlay.sh

rm -rf $W
mkdir -p $W
# autoconf and automake from their stages: their scripts name the
# installed paths of their files; these variables give them the overlay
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
case " $OVUSED " in
*" brim_automake "*)
	AUTOMAKE_LIBDIR=`echo $OV/share/automake-*`
	ACLOCAL_AUTOMAKE_DIR=`echo $OV/share/aclocal-*`
	export AUTOMAKE_LIBDIR ACLOCAL_AUTOMAKE_DIR
	# (the Perl modules of automake: @INC has only their installed path)
	PERL5LIB=$AUTOMAKE_LIBDIR
	export PERL5LIB
	;;
esac
autoconf --version | sed 1q
automake --version | sed 1q

cd $W
xz -dc $D/dl/libtool-$V.tar.xz | tar xf -
cd libtool-$V
if [ -f $K/libtool-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/libtool-$V-irix.patch
	find . -name '*.orig' -print | xargs rm -f
	# the patched sources are now newer than the files made from them,
	# which make would make again (aclocal, autoconf, autoheader,
	# automake, help2man): the patch gives the two configure scripts the
	# change it makes in m4/libtool.m4, and changes nothing that the
	# others are made of (aclocal.m4 only includes m4/libtool.m4; the
	# --help text of libtool-next-version stays the same)
	for f in aclocal.m4 libltdl/aclocal.m4 config-h.in libltdl/config-h.in \
		configure libltdl/configure Makefile.in libltdl/Makefile.in \
		libltdl/stamp-mk doc/libtool-next-version.1; do
		test -f $f || { echo "build.sh: no $f" >&2; exit 1; }
		touch $f
	done
fi

# MIPSpro (c99 for C, CC for C++, f77 and f90 for the tests of Fortran):
#   the compilers that the installed libtool script is set up for, those
#   of most brimbelle packages (README: MIPSpro first). libltdl, the only
#   C of libtool, has none of the constructions that MIPSpro refuses (the
#   finders of tools/mipspro: no hit). The packages that run libtoolize
#   make their own libtool script, for their own compilers.
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (libltdl).
F="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196,1189"
CC="c99 -n32" CXX="CC -n32" F77="f77 -n32" FC="f90 -n32" CFLAGS="$F" CXXFLAGS="$F" \
FFLAGS="-n32 -mips4 -O2" FCFLAGS="-n32 -mips4 -O2" \
LDFLAGS="-Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --disable-static \
	> $W/configure.log 2>&1 || { tail -20 $W/configure.log >&2; exit 1; }
egrep '^checking (for BSD- or MS-compatible name lister|whether the .* linker|dynamic linker characteristics|if libtool supports shared|for ld used by)' $W/configure.log | sort -u || true
gmake > $W/make.log 2>&1 || { tail -20 $W/make.log >&2; exit 1; }
echo "warnings: `egrep -c 'WARNING' $W/make.log || true`"

if [ -z "$NOCHECK" ]; then
	# one test in three (about 60), unless TESTS gives their numbers or
	# "all"; never "versioning": for the IRIX version type, libtool
	# lists in -set_version every revision up to the current one, and
	# the test gives the revision 1234567890123456789, a loop that does
	# not end (a TODO of the test says that it fails on IRIX); nor "Run
	# tests with low max_cmd_len", which runs again every test with the
	# keyword libtool (some hours), "versioning" among them
	gmake tests/testsuite > /dev/null 2>&1 || true
	bash tests/testsuite -l > $W/list.txt
	n=`egrep -c '^ *[0-9]+: ' $W/list.txt || true`
	v=`perl -ne 'print "$1 " if /^ *(\d+): (versioning\.at:\d+ +versioning|cmdline_wrap\.at:\d+ +Run tests with low max_cmd_len)$/' $W/list.txt`
	[ `echo $v | wc -w` = 2 ] || { echo "build.sh: the tests to leave out: $v" >&2; exit 1; }
	case "$TESTS" in
	"") TESTS=`perl -e '($n, @v) = @ARGV; %v = map { $_ => 1 } @v; print join(" ", grep { $_ % 3 == 1 && !$v{$_} } 1 .. $n)' $n $v` ;;
	all) TESTS=`perl -e '($n, @v) = @ARGV; %v = map { $_ => 1 } @v; print join(" ", grep { !$v{$_} } 1 .. $n)' $n $v` ;;
	esac
	echo "tests: `echo $TESTS | wc -w | tr -d ' '` of $n (without $v)"
	gmake check TESTSUITEFLAGS="$TESTS" > $W/check.log 2>&1 || true
	perl -ne 'print if /^## -+ ##$/ .. 0' $W/check.log | egrep -v '^## -+ ##$|^$' | sed 30q || true
	egrep '^ *[0-9]+: .*(FAILED|expected failure|skipped)' $W/check.log | sort | uniq -c | sed 40q || true
fi

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
cd $S$B
rm -rf share/info
find . -name '*.la' -print | xargs rm -f
/usr/bin/strip lib32/libltdl.so.* 2>/dev/null || true
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in `find . -type f -print | sort`; do
	case "`file $f`" in *ELF*) ;; *) continue ;; esac
	echo "$f:" `elfdump -L $f | egrep 'SONAME|NEEDED|RPATH' | awk '{print $3}'`
	case "`elfdump -L $f | egrep RPATH || true`" in
	*build*|*stage*|*overlay*) echo "build.sh: $f: bad run path" >&2; exit 1 ;;
	esac
done
if egrep -l "/usr/nekoware|$D" bin/* share/libtool/build-aux/* share/aclocal/*.m4; then
	echo "build.sh: a path of the build or of Nekoware" >&2; exit 1
fi
sh $D/tools/symcheck.sh $S > $W/sym.list ||
	{ echo "build.sh: symbols that no library defines:" >&2; cat $W/sym.list >&2; exit 1; }
egrep '^(CC|LTCC|NM|AR|LD)=' bin/libtool | sort -u
$S$B/bin/libtool --version | sed 1q

mkdir -p src/brim_libtool
cp $D/dl/libtool-$V.tar.xz src/brim_libtool/
if [ -f $K/libtool-$V-irix.patch ]; then cp $K/libtool-$V-irix.patch src/brim_libtool/; fi
cd $S
find . \( -type f -o -type l \) -print | sort | sed 60q
