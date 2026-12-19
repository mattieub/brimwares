#!/bin/sh
# build.sh: build libXft 2.3.9 for brim_libxft with MIPSpro, brim_bash and
# brim_gmake, against brim_libxrender, brim_fontconfig, brim_freetype and
# the libX11 of IRIX, and install it in stage/brim_libxft.
set -e
V=2.3.9
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) write their temporary files in
# TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libxft
S=$D/stage/brim_libxft
B=/usr/brimbelle
W=$D/build/libxft
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
PKG_CONFIG_PATH=$B/lib32/pkgconfig
export PKG_CONFIG_PATH

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/libXft-$V.tar.xz | tar xf -
cd libXft-$V
# include/X11/Xft/Xft.h.in, src/xftint.h: _X_SENTINEL, _X_EXPORT,
# _X_HIDDEN, _X_UNUSED, which the Xfuncproto.h of IRIX does not define
GIT_CEILING_DIRECTORIES=$D/build git apply -p1 $K/libXft-$V-irix.patch

# XRENDER_CFLAGS and XRENDER_LIBS: IRIX has no x11.pc nor xproto.pc
#   (pkg-config is not asked when both are given); freetype2 and
#   fontconfig come from pkg-config.
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (any program may load it with libpthread).
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -Wl,-no_unresolved: a function that a library lacks stops the link of
#   libXft.so, not a program at run time.
CC="c99 -n32" \
CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196" \
LDFLAGS="-L$B/lib32 -Wl,-rpath,$B/lib32 -Wl,-no_unresolved" \
XRENDER_CFLAGS="-I$B/include" XRENDER_LIBS="-L$B/lib32 -lXrender -lX11" \
bash ./configure --prefix=$B --libdir=$B/lib32 --mandir=$B/share/man \
	--disable-dependency-tracking --enable-shared --enable-static \
	> $W/configure.log 2>&1 || { tail -30 $W/configure.log >&2; exit 1; }
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || {
	tail -30 $W/install.log >&2; exit 1; }
cd $S$B
rm -f lib32/*.la
rm -rf share/doc
# libtool installs them 0644; IRIX shared objects are usually 0755
chmod 755 lib32/libXft.so.*.*
# xft.pc without "Requires: xproto": IRIX has no xproto.pc, and
# pkg-config refused xft for it (xrender, fontconfig and freetype2 of
# brimbelle have theirs)
sed 's/^Requires: xproto$/Requires:/' lib32/pkgconfig/xft.pc > lib32/pkgconfig/xft.pc.new
mv lib32/pkgconfig/xft.pc.new lib32/pkgconfig/xft.pc
chmod 644 lib32/pkgconfig/xft.pc
egrep '^Requires' lib32/pkgconfig/xft.pc
PKG_CONFIG_PATH=$S$B/lib32/pkgconfig:$B/lib32/pkgconfig \
	pkg-config --cflags --libs xft
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in lib32/libXft.so.*.*; do
	echo "== $f"; elfdump -L $f | egrep 'SONAME|RPATH|NEEDED'
done

# a program built like a user's, against the staged library and header
# (Xft.h must compile with the Xfuncproto.h of IRIX); without a display
c99 -n32 -mips4 -O2 -diag_error 1196 -I$S$B/include -I$B/include \
	-I$B/include/freetype2 -o $W/xfttest $K/xfttest.c \
	-L$S$B/lib32 -L$B/lib32 -lXft -lfontconfig -lXrender -lX11 -rpath $B/lib32
(
LD_LIBRARYN32_PATH=$S$B/lib32
export LD_LIBRARYN32_PATH
DISPLAY=
export DISPLAY
$W/xfttest
)
mkdir -p src/brim_libxft
cp $D/dl/libXft-$V.tar.xz $K/libXft-$V-irix.patch $K/xfttest.c src/brim_libxft/
find . \( -type f -o -type l \) -print | sort | egrep -v '/man3/'
echo "`ls share/man/man3 | wc -l` pages in share/man/man3"
