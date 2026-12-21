#!/bin/sh
# build.sh: build Expat 2.11.0 for brim_expat with MIPSpro, brim_bash and
# brim_gmake, and install it in stage/brim_expat.
# CHECK=1 also runs the test suite (results in build/expat/check.log).
set -e
V=2.11.0
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_expat
S=$D/stage/brim_expat
B=/usr/brimbelle
W=$D/build/expat
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/expat-$V.tar.gz | tar xf -
cd expat-$V
# The IRIX patch: IRIX has neither O_CLOEXEC (lib/random_dev_urandom.c:
# FD_CLOEXEC set with fcntl right after open instead) nor O_NOFOLLOW
# (xmlwf/xmlwf.c: xmlwf -d refuses a symbolic link as output file with
# lstat before open instead; and _POSIX_C_SOURCE, which xmlwf.c defines
# for O_NOFOLLOW, is left out on IRIX, where it hides lstat).
patch -p1 -s < $K/expat-$V-irix.patch
find . -name '*.orig' -print | xargs rm -f

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (any program may load it with libpthread).
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# -n32 is in CC, not in LDFLAGS: LDFLAGS also goes to g++, which refuses it.
# CXX: configure wants a C++11 compiler when the tests are built, though
#   they are all in C (no C++ is compiled). g++ 4.7 (brim_gcc) fails the
#   C++11 test of autoconf-archive only on constexpr auto in a variadic
#   template (fixed in gcc 4.8): its answer for -std=c++11 is given in
#   the cache variable. MIPSpro CC knows no C++11.
# --with-dev-urandom: the salt of the hash tables (against hash flooding)
#   comes from /dev/urandom (IRIX has no arc4random, getrandom nor
#   getentropy); configure does not look for it by itself, and the salt
#   would then be the time and the PID only.
# --without-docbook: no docbook2man; the xmlwf.1 of the tarball is
#   installed.
CC="c99 -n32" CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196" \
CXX="$B/gcc-4.7/bin/g++ -mabi=n32" CXXFLAGS="-O2" \
ax_cv_cxx_compile_cxx11__std_cpp11=yes \
bash ./configure --prefix=$B --libdir=$B/lib32 \
	--disable-dependency-tracking --enable-shared --enable-static \
	--without-docbook --without-examples --with-dev-urandom
egrep '^#define (XML_DEV_URANDOM|HAVE_ARC4RANDOM|HAVE_GETRANDOM|HAVE_GETENTROPY|HAVE_SYSCALL_GETRANDOM)' \
	expat_config.h
# lib/xmltok.c at -O1: MIPSpro -O2 miscompiles XmlInitUnknownEncoding(), which
# crashes (SIGSEGV) on the table of an encoding such as mac-roman given by
# an unknown encoding handler (python3: test_pyexpat, test_xml_etree).
# The tests of expat do not reach it. brimbelle tools/mipspro, bug 3.
gmake -C lib xmltok.lo \
	CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O1 -D_SGI_MP_SOURCE -diag_error 1035,1196"
gmake

if [ -n "$CHECK" ]; then
	# 1. All built by MIPSpro. The documents of the UTF-16 big-endian
	#    tests (and the input of the SipHash test) are automatic char
	#    arrays initialized by a string that begins with a NUL, which
	#    MIPSpro fills with zeros (brimbelle tools/mipspro, bug 5): those
	#    tests fail, on their data. libexpat has no such initializer.
	gmake check > $W/check.log 2>&1 || true
	cp tests/runtests.log $W/runtests-mipspro.log
	# 2. The test programs built again by gcc (brim_gcc), linked with the
	#    library of the tests, lib/libtestpat (the sources of libexpat
	#    with XML_TESTING), still built by MIPSpro: the code under test
	#    is MIPSpro's. __c99: the IRIX <math.h> defines NAN and INFINITY
	#    only for MIPSpro c99. -fno-strict-aliasing: as configure gives
	#    gcc (test_misc_no_proven_strict_aliasing checks it; MIPSpro
	#    assumes no strict aliasing: -OPT:alias=any by default).
	(cd tests && rm -f *.o runtests runtests.log runtests.trs test-suite.log &&
	 gmake check CC="$B/gcc-4.7/bin/gcc -mabi=n32" \
		CFLAGS="-std=gnu99 -D__c99 -O2 -fno-strict-aliasing -D_SGI_MP_SOURCE") \
		> $W/check-gcc.log 2>&1 || true
	cp tests/runtests.log $W/runtests-gcc.log
	for t in mipspro gcc; do
		echo "== test programs built by $t:"
		egrep '^[0-9]+%: Checks:' $W/runtests-$t.log || true
	done
fi

rm -rf $S
gmake install DESTDIR=$S
# xmlwf: libtool cannot relink programs against libraries in DESTDIR on
# IRIX, and installed its wrapper script. Link it by hand against the
# staged library, with /usr/brimbelle/lib32 as the only rpath.
c99 -n32 -mips4 -TARG:proc=r12000 -O2 -o $S$B/bin/xmlwf xmlwf/xmlwf-*.o \
	-L$S$B/lib32 -lexpat -lm -rpath $B/lib32
cd $S$B
rm -f lib32/*.la
rm -rf share/doc
/usr/bin/strip bin/xmlwf
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
# the installed xmlwf against the staged library: a well-formed document,
# a broken one, and the source of the hash salt
(
LD_LIBRARYN32_PATH=$S$B/lib32
export LD_LIBRARYN32_PATH
printf '<?xml version="1.0"?>\n<a><b c="d">e</b></a>\n' > $W/ok.xml
printf '<a><b></a>\n' > $W/bad.xml
# (outputs in files: with set -e, the IRIX sh exits at an assignment from
# a failing command substitution, even in an if condition)
if bin/xmlwf $W/ok.xml > $W/ok.out 2>&1; then :; else
	echo "build.sh: xmlwf ok.xml:" >&2; cat $W/ok.out >&2; exit 1
fi
if [ -s $W/ok.out ]; then
	echo "build.sh: xmlwf ok.xml:" >&2; cat $W/ok.out >&2; exit 1
fi
if bin/xmlwf $W/bad.xml > $W/bad.out 2>&1; then
	echo "build.sh: xmlwf bad.xml passed" >&2; exit 1
fi
if egrep 'mismatched tag' $W/bad.out > /dev/null; then :; else
	echo "build.sh: xmlwf bad.xml:" >&2; cat $W/bad.out >&2; exit 1
fi
r=`EXPAT_ENTROPY_DEBUG=1 bin/xmlwf $W/ok.xml 2>&1`
case "$r" in
*"/dev/urandom"*) ;;
*) echo "build.sh: hash salt not from /dev/urandom: $r" >&2; exit 1 ;;
esac
echo "$r" | sed 1q
)	# no "|| exit 1": it would turn off set -e in the subshell
elfdump -L bin/xmlwf | egrep 'RPATH|NEEDED'
mkdir -p src/brim_expat
cp $D/dl/expat-$V.tar.gz $K/expat-$V-irix.patch src/brim_expat/
