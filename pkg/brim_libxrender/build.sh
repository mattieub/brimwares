#!/bin/sh
# build.sh: build libXrender 0.9.13 for brim_libxrender with MIPSpro,
# brim_bash and brim_gmake, against the libX11 of IRIX, with the RENDER
# protocol headers of xorgproto 2026.1, and install it in
# stage/brim_libxrender.
set -e
V=0.9.13
P=2026.1
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) write their temporary files in
# TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libxrender
S=$D/stage/brim_libxrender
B=/usr/brimbelle
W=$D/build/libxrender
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W/proto/X11/extensions
cd $W
# IRIX has no RENDER headers (its X server has no RENDER extension):
# render.h and renderproto.h of xorgproto, installed with the library
xz -dc $D/dl/xorgproto-$P.tar.xz | tar xf - \
	xorgproto-$P/include/X11/extensions/render.h \
	xorgproto-$P/include/X11/extensions/renderproto.h \
	xorgproto-$P/COPYING-renderproto
# render.h includes <X11/Xdefs.h> (X11R6.7) for XID only: the X.h of
# IRIX defines XID and Atom without the _XTYPEDEF_ guards of Xdefs.h,
# which would define them a second time: <X11/X.h> in its place
sed 's,^#include <X11/Xdefs\.h>$,#include <X11/X.h>  /* brimbelle: IRIX has no Xdefs.h */,' \
	xorgproto-$P/include/X11/extensions/render.h > proto/X11/extensions/render.h
if egrep Xdefs proto/X11/extensions/render.h | egrep -v brimbelle > /dev/null; then
	echo "build.sh: render.h still includes Xdefs.h" >&2; exit 1
fi
cp xorgproto-$P/include/X11/extensions/renderproto.h proto/X11/extensions/
xz -dc $D/dl/libXrender-$V.tar.xz | tar xf -
cd libXrender-$V
# src/Xrenderint.h: _XEatDataWords, src/Picture.c: the region structure
# (Xregion.h), which the Xlib of IRIX does not have
GIT_CEILING_DIRECTORIES=$D/build git apply -p1 $K/libXrender-$V-irix.patch

# RENDER_CFLAGS and RENDER_LIBS: IRIX has no x11.pc nor renderproto.pc
#   (pkg-config is not asked when both are given).
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (any program may load it with libpthread).
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -Wl,-no_unresolved: a function of Xlib that the libX11 of IRIX lacks
#   stops the link of libXrender.so, not a program at run time.
CC="c99 -n32" \
CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196" \
CPPFLAGS="-I$W/proto" LDFLAGS="-Wl,-no_unresolved" \
RENDER_CFLAGS="-I$W/proto" RENDER_LIBS="-lX11" \
bash ./configure --prefix=$B --libdir=$B/lib32 \
	--disable-dependency-tracking --enable-shared --enable-static \
	> $W/configure.log 2>&1 || { tail -30 $W/configure.log >&2; exit 1; }
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || {
	tail -30 $W/install.log >&2; exit 1; }
cd $S$B
rm -f lib32/*.la
rm -rf share/doc
mkdir -p include/X11/extensions
cp $W/proto/X11/extensions/render.h $W/proto/X11/extensions/renderproto.h \
	include/X11/extensions/
chmod 644 include/X11/extensions/render.h include/X11/extensions/renderproto.h
# xrender.pc without its Requires (xproto renderproto x11): IRIX has none
# of these .pc files, and pkg-config refused xrender for them
sed -e 's/^Requires:.*$/Requires:/' \
	-e 's/^Libs: \(.*\)$/Libs: \1\nLibs.private: -lX11/' \
	lib32/pkgconfig/xrender.pc > lib32/pkgconfig/xrender.pc.new
mv lib32/pkgconfig/xrender.pc.new lib32/pkgconfig/xrender.pc
chmod 644 lib32/pkgconfig/xrender.pc
cat lib32/pkgconfig/xrender.pc
PKG_CONFIG_PATH=$S$B/lib32/pkgconfig PKG_CONFIG_LIBDIR=$S$B/lib32/pkgconfig \
	pkg-config --cflags --libs xrender
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in lib32/libXrender.so.*.*; do
	echo "== $f"; elfdump -L $f | egrep 'SONAME|RPATH|NEEDED'
done

# a program built like a user's, against the staged library: every
# function of Xrender.h resolved, and without a display, a clean failure
cat > $W/xr.c <<'EOC'
#include <stdio.h>
#include <X11/Xlib.h>
#include <X11/extensions/Xrender.h>
int main (void)
{
	Display *dpy = XOpenDisplay (NULL);
	int ev, er, ma = 0, mi = 0;
	void *f[] = { (void *) XRenderFindVisualFormat,
		(void *) XRenderCreatePicture, (void *) XRenderComposite,
		(void *) XRenderFillRectangle, (void *) XRenderCreateGlyphSet,
		(void *) XRenderAddGlyphs, (void *) XRenderCompositeString8,
		(void *) XRenderSetPictureTransform, (void *) XRenderQueryFilters,
		(void *) XRenderCreateLinearGradient, (void *) XRenderCompositeTrapezoids };
	printf ("%d functions of Xrender linked\n", (int) (sizeof f / sizeof f[0]));
	if (dpy == NULL)
		return printf ("no display\n"), 0;
	if (XRenderQueryExtension (dpy, &ev, &er) && XRenderQueryVersion (dpy, &ma, &mi))
		printf ("RENDER %d.%d\n", ma, mi);
	else
		printf ("the X server has no RENDER extension\n");
	XCloseDisplay (dpy);
	return 0;
}
EOC
c99 -n32 -mips4 -O2 -diag_error 1196 -I$S$B/include -o $W/xr $W/xr.c \
	-L$S$B/lib32 -lXrender -lX11 -rpath $B/lib32
(
LD_LIBRARYN32_PATH=$S$B/lib32
export LD_LIBRARYN32_PATH
DISPLAY=
export DISPLAY
$W/xr
)
mkdir -p src/brim_libxrender
cp $D/dl/libXrender-$V.tar.xz $D/dl/xorgproto-$P.tar.xz $K/libXrender-$V-irix.patch src/brim_libxrender/
find . \( -type f -o -type l \) -print | sort
