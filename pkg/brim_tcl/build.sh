#!/bin/sh
# build.sh: build Tcl 8.6.18 for brim_tcl with MIPSpro, brim_bash and
# brim_gmake, and install it in stage/brim_tcl.
# CHECK=1 also runs the test suite (gmake test: build/tcl/check.log).
set -e
V=8.6.18
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_tcl
S=$D/stage/brim_tcl
B=/usr/brimbelle
W=$D/build/tcl
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
CONFIG_SHELL=$B/bin/bash
export PATH CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/tcl$V-src.tar.gz | tar xf -
cd tcl$V
# Tcl alone: the bundled packages (itcl, sqlite3, tdbc, thread) are not
# needed by expect and DejaGnu, the reason for brim_tcl
rm -rf pkgs
cd unix

# tcl.m4 knows IRIX64-6.* (MIPSpro, ld -n32 -shared, -rpath).
# cc-3970 (pointer converted to an integer of the same size) is harmless
# in n32. zlib: the one of brim_zlib, not the zlib 1.2.3 of IRIX
# (ifl_dev, /usr/include/zlib.h): the Makefile gives CFLAGS, not
# CPPFLAGS, to the compiler, and LDFLAGS to the ld of libtcl.
# --enable-man-symlinks: one page has up to 20 names, hard links that
# inst would copy one by one
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
# library: libtcl links libpthread (8.6 is threaded by default); 8.6.18-1
# used the global errno
CC=c99 \
CPPFLAGS=-I$B/include \
CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196 -woff 3970 -I$B/include" \
LDFLAGS="-n32 -L$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --mandir=$B/share/man \
	--enable-man-symlinks \
	> $W/configure.log 2>&1 || { tail -30 $W/configure.log; exit 1; }
egrep "^checking (system version|for building with threads|if 64bit|how to build libraries)|tzdata|deflateSetHeader" $W/configure.log || true
# configure must have kept our compiler and flags
egrep "^(CC|CFLAGS|LDFLAGS)[ 	]*=" Makefile
egrep "^CC[ 	]*=[ 	]*c99\$" Makefile > /dev/null || { echo "build.sh: configure did not take CC=c99" >&2; exit 1; }
# dltest (the extensions loaded by the tests) adds gcc warning options to
# CFLAGS, which c99 refuses
sed -e 's/ -Wall -Wextra -Wc++-compat -Wconversion -Werror$//' dltest/Makefile > $W/dltest.mk
cat $W/dltest.mk > dltest/Makefile
if egrep -e "-Wextra" dltest/Makefile; then
	echo "build.sh: dltest/Makefile still has gcc options" >&2; exit 1
fi
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log; exit 1; }
# libtcl must take libz from /usr/brimbelle/lib32 (its rpath): the soname
# of brim_zlib is libz.so.1, the one of the IRIX zlib is libz.so
elfdump -L libtcl8.6.so | egrep "NEEDED|RPATH"
elfdump -L libtcl8.6.so | egrep "NEEDED[ 	]*libz\.so\.1\$" > /dev/null ||
	{ echo "build.sh: libtcl is not linked with the libz of brim_zlib" >&2; exit 1; }

# a first check: tclsh from the build tree
x=`echo 'puts "[info patchlevel] [expr {2**40}] [string toupper irix] [clock format 0 -gmt 1 -format %Y]"' | \
	LD_LIBRARYN32_PATH=. TCL_LIBRARY=../library ./tclsh`
case "$x" in
"$V 1099511627776 IRIX 1970") echo "check: $x" ;;
*) echo "build.sh: the built tclsh fails its first check: $x" >&2; exit 1 ;;
esac

if [ -n "$CHECK" ]; then
	touch $W/tmp.marker
	gmake test > $W/check.log 2>&1 < /dev/null || true
	egrep "^all.tcl:|^Sourced|^Files with failing tests|^Number of tests skipped" \
		$W/check.log || true
	echo "files left in /tmp and /var/tmp:"
	find /tmp /var/tmp -user `id -un` -newer $W/tmp.marker -print 2> /dev/null || true
fi

rm -rf $S
# the private headers too (tclInt.h, tclPort.h...): expect needs them
gmake install install-private-headers DESTDIR=$S > $W/install.log 2>&1 ||
	{ tail -30 $W/install.log; exit 1; }
# man3/Thread.3 is also the page of the Thread module of perl
# (brim_perl): the Tcl page takes the name Tcl_CreateThread.3
(
cd $S$B/share/man/man3
rm Tcl_CreateThread.3
mv Thread.3 Tcl_CreateThread.3
for f in `ls -l | awk '$NF == "Thread.3" {print $(NF - 2)}'`; do
	rm $f
	ln -s Tcl_CreateThread.3 $f
done
)
cd $S$B
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
# scripts call tclsh by that name
ln -s tclsh8.6 bin/tclsh
# an archive, not a program (Tcl installs it 0755)
chmod 644 lib32/libtclstub8.6.a
# tclConfig.sh: TCL_BUILD_LIB_SPEC, TCL_BUILD_STUB_LIB_SPEC,
# TCL_BUILD_STUB_LIB_PATH and TCL_SRC_DIR name the build tree: point them
# at the installed files, as Debian does (the private headers are in
# /usr/brimbelle/include)
sed -e "s|$W/tcl$V/unix|$B/lib32|g" \
    -e "s|^TCL_SRC_DIR=.*|TCL_SRC_DIR='$B/include'|" \
    lib32/tclConfig.sh > $W/tclConfig.sh
cat $W/tclConfig.sh > lib32/tclConfig.sh
if grep "$W" lib32/tclConfig.sh; then
	echo "build.sh: tclConfig.sh still names the build tree" >&2
	exit 1
fi
mkdir -p src/brim_tcl
cp $D/dl/tcl$V-src.tar.gz src/brim_tcl/
