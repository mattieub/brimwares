#!/bin/sh
# build.sh: build DejaGnu 1.6.3 for brim_dejagnu and install it in
# stage/brim_dejagnu. DejaGnu is Bourne shell, Tcl/Expect and awk; the
# compilers only build unit, the C++ test of dejagnu.h.
# CHECK=1 also runs the test suite (gmake check: build/dejagnu/check.log).
set -e
V=1.6.3
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_dejagnu
S=$D/stage/brim_dejagnu
B=/usr/brimbelle
W=$D/build/dejagnu
# brimbelle first: IRIX has its own Tcl 7.4 and Expect (sgitcl,
# /usr/bin/tclsh and /usr/bin/expect), too old for DejaGnu
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
CONFIG_SHELL=$B/bin/bash
export PATH CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/dejagnu-$V.tar.gz | tar xf -
cd dejagnu-$V

# CC and CXX only build the test program unit (unit.cc, through the C++
# part of dejagnu.h): MIPSpro, C++ with its standard library (-LANG:std)
CC=c99 CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2" \
CXX=CC CXXFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -LANG:std" \
LDFLAGS=-n32 \
bash ./configure --prefix=$B --mandir=$B/share/man --infodir=$B/share/info \
	> $W/configure.log 2>&1 || { tail -30 $W/configure.log; exit 1; }
egrep "^checking for (gawk|mawk|nawk)|GNU C\+\+" $W/configure.log || true
gmake SHELL=$B/bin/bash > $W/make.log 2>&1 || { tail -30 $W/make.log; exit 1; }

# a first check: runtest with the Expect and the Tcl of brimbelle
x=`./runtest --version 2>&1 | tr "\t\n" "  "`
case "$x" in
"DejaGnu version 1.6.3 Expect version 5.45.4 Tcl version 8.6 ") echo "check: $x" ;;
*) echo "build.sh: the built runtest fails its first check: $x" >&2; exit 1 ;;
esac

if [ -n "$CHECK" ]; then
	touch $W/tmp.marker
	gmake SHELL=$B/bin/bash check > $W/check.log 2>&1 < /dev/null || true
	for s in *.sum; do
		echo "$s:" `egrep "^# of " $s | tr -s "\t" " "`
		egrep "^(FAIL|ERROR|UNRESOLVED|XPASS):" $s || true
	done
	echo "files left in /tmp and /var/tmp:"
	find /tmp /var/tmp -user `id -un` -newer $W/tmp.marker -print 2> /dev/null || true
fi

rm -rf $S
gmake SHELL=$B/bin/bash install DESTDIR=$S > $W/install.log 2>&1 ||
	{ tail -30 $W/install.log; exit 1; }
cd $S$B
# info pages need GNU info; the manual (doc/dejagnu.texi and
# doc/dejagnu.info) is in the source
rm -rf share/info
mkdir -p src/brim_dejagnu
cp $D/dl/dejagnu-$V.tar.gz src/brim_dejagnu/
