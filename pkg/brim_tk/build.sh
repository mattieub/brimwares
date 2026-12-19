#!/bin/sh
# build.sh: build Tk 8.6.18 for brim_tk with MIPSpro, brim_bash and
# brim_gmake, over brim_tcl, with antialiased fonts by Xft (brim_libxft),
# and install it in stage/brim_tk.
# CHECK=1 also runs the test suite (gmake test: build/tk/check.log); it
# opens windows on $DISPLAY.
set -e
V=8.6.18
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) and the tests write their temporary
# files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_tk
S=$D/stage/brim_tk
B=/usr/brimbelle
W=$D/build/tk
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
CONFIG_SHELL=$B/bin/bash
PKG_CONFIG_PATH=$B/lib32/pkgconfig
export PATH CONFIG_SHELL PKG_CONFIG_PATH

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/tk$V-src.tar.gz | tar xf -
cd tk$V
# tkUnixEvent.c: a declaration of XSetIMValues, which the Xlib.h of IRIX
# lacks
GIT_CEILING_DIRECTORIES=$D/build git apply -p1 $K/tk-$V-irix.patch
cd unix

# tcl.m4 knows IRIX64-6.* (MIPSpro, ld -n32 -shared, -rpath), as for
# brim_tcl, whose tclConfig.sh gives the Tcl side.
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
# library (libtk links libpthread through libtcl).
# cc-3970 (pointer converted to an integer of the same size) is harmless
# in n32.
# --enable-xft: fonts by Xft, fontconfig and FreeType of brimbelle
# (pkg-config xft); the X server of IRIX has no RENDER: Xft draws
# through the core protocol, slower than the core fonts.
CC=c99 \
CPPFLAGS=-I$B/include \
CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196 -woff 3970 -I$B/include" \
LDFLAGS="-n32 -L$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --mandir=$B/share/man \
	--with-tcl=$B/lib32 --enable-xft --enable-man-symlinks \
	> $W/configure.log 2>&1 || { tail -30 $W/configure.log; exit 1; }
egrep "^checking (system version|for building with threads|how to build libraries|whether to use xft|for X11|for X)|xft|Xss|Xft" $W/configure.log || true
egrep "^(CC|CFLAGS|LDFLAGS|LIBS|XFT_CFLAGS|XFT_LIBS|XINCLUDES|XLIBSW)[ 	]*=" Makefile
egrep "^CC[ 	]*=[ 	]*c99\$" Makefile > /dev/null || { echo "build.sh: configure did not take CC=c99" >&2; exit 1; }
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log; exit 1; }
elfdump -L libtk8.6.so | egrep "NEEDED|RPATH"
elfdump -L libtk8.6.so | egrep "NEEDED[ 	]*libXft" > /dev/null ||
	{ echo "build.sh: libtk is not linked with libXft" >&2; exit 1; }

if [ -n "$CHECK" ]; then
	gmake test > $W/check.log 2>&1 < /dev/null || true
	egrep "^all.tcl:|^Sourced|^Files with failing tests|^Number of tests skipped" \
		$W/check.log || true
fi

rm -rf $S
gmake install install-private-headers DESTDIR=$S > $W/install.log 2>&1 ||
	{ tail -30 $W/install.log; exit 1; }
cd $S$B
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
# scripts call wish by that name
ln -s wish8.6 bin/wish
# an archive, not a program
chmod 644 lib32/libtkstub8.6.a
# tkConfig.sh names the build tree, as tclConfig.sh did: point it at the
# installed files
sed -e "s|$W/tk$V/unix|$B/lib32|g" \
    -e "s|^TK_SRC_DIR=.*|TK_SRC_DIR='$B/include'|" \
    lib32/tkConfig.sh > $W/tkConfig.sh
cat $W/tkConfig.sh > lib32/tkConfig.sh
if grep "$W" lib32/tkConfig.sh; then
	echo "build.sh: tkConfig.sh still names the build tree" >&2
	exit 1
fi
# a first check without a display: libtk loads into tclsh and asks for one
x=`unset DISPLAY; echo 'if {[catch {load '$S$B'/lib32/libtk8.6.so Tk} e]} {puts $e} else {puts loaded}' |
	LD_LIBRARYN32_PATH=$S$B/lib32 TK_LIBRARY=$S$B/lib/tk8.6 tclsh8.6 2>&1`
echo "check: $x"
case "$x" in
*"no display name"*) ;;
*) echo "build.sh: libtk does not load" >&2; exit 1 ;;
esac
mkdir -p src/brim_tk
cp $D/dl/tk$V-src.tar.gz src/brim_tk/
cp $K/tk-$V-irix.patch src/brim_tk/
find . \( -type f -o -type l \) -print | sort
