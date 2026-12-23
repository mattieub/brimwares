#!/bin/sh
# build.sh: write the pkg-config files of the X11 libraries of IRIX for
# brim_x11pc: libX11, libXext and libXi of x_eoe and x_dev 6.5.30 (based
# on X11R6.6), in /usr/lib32 and /usr/include, which have none. Meson
# and configure find X11 through pkg-config only (cairo, GTK...). Check
# them with pkgconf, Meson, gcc and MIPSpro, and on the X server when
# DISPLAY is set.
set -e
V=1.0
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_x11pc
S=$D/stage/brim_x11pc
B=/usr/brimbelle
W=$D/build/x11pc
PATH=$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

rm -rf $W $S
mkdir -p $W $S$B/lib32/pkgconfig
# pc NAME LIBRARY REQUIRES DESCRIPTION
# Version 1.0.0: the libraries of IRIX are older than the modular X.Org
# releases, whose numbers began at 1.0.0 (X11R7.0, 2005). The checks for
# a modern libX11 (x11 >= 1.6: XGetEventData, xcb) fail, as they must.
# -L/usr/lib32 and -I/usr/include are the system directories of pkgconf
# (pc_system_libdirs, pc_system_includedirs): it leaves them out.
pc () {
	cat > $S$B/lib32/pkgconfig/$1.pc <<EOP
# $1.pc: lib$2 of IRIX 6.5.30 (X11R6.6), in /usr/lib32;
# written by brimbelle (brim_x11pc), not by X.Org
prefix=/usr
exec_prefix=\${prefix}
libdir=\${exec_prefix}/lib32
includedir=\${prefix}/include

Name: $2
Description: $4
Version: 1.0.0
Requires: $3
Cflags: -I\${includedir}
Libs: -L\${libdir} -l$2
EOP
}
pc x11 X11 "" "X11 client library of IRIX (X11R6.6)"
pc xext Xext "x11" "Misc X extension library of IRIX (SHAPE, MIT-SHM, SYNC, DOUBLE-BUFFER...)"
pc xi Xi "xext x11" "X Input extension library of IRIX (XInput 1.x, no XI2)"
chmod 644 $S$B/lib32/pkgconfig/*.pc

PKG_CONFIG_PATH=$S$B/lib32/pkgconfig
export PKG_CONFIG_PATH
for m in x11 xext xi; do
	echo "$m `pkg-config --modversion $m`: [`pkg-config --cflags $m`] [`pkg-config --libs $m`]"
done
echo "xi xrender static: `pkg-config --static --libs xi xrender`"
if pkg-config 'x11 >= 1.6'; then echo "build.sh: x11 >= 1.6 accepted" >&2; exit 1; fi

# a program of the X libraries: the extensions of the server (XInput,
# MIT-SHM, SHAPE, and RENDER, which the X server of IRIX has not), with
# gcc and MIPSpro, and with Meson as cairo and GTK will find them
cat > $W/xt.c <<'EOC'
#include <stdio.h>
#include <X11/Xlib.h>
#include <X11/Xutil.h>	/* Region, for the shape.h of IRIX */
#include <X11/extensions/XShm.h>
#include <X11/extensions/shape.h>
#include <X11/extensions/XInput.h>
#include <X11/extensions/Xrender.h>

int
main (void)
{
	Display *d = XOpenDisplay (NULL);
	XExtensionVersion *xi;
	int ev, er, maj, min;
	Bool pix;

	if (d == NULL) {
		printf ("xt: no display\n");
		return 1;
	}
	printf ("xt: %s %d, depth %d, visual class %d\n", ServerVendor (d),
		VendorRelease (d), DefaultDepth (d, DefaultScreen (d)),
		DefaultVisual (d, DefaultScreen (d))->class);
	xi = XGetExtensionVersion (d, INAME);
	if (xi != NULL && xi != (XExtensionVersion *) NoSuchExtension) {
		printf ("xt: XInput %d.%d\n", xi->major_version, xi->minor_version);
		XFree (xi);
	}
	printf ("xt: MIT-SHM %s, SHAPE %s, RENDER %s\n",
		XShmQueryVersion (d, &maj, &min, &pix) ? "yes" : "no",
		XShapeQueryExtension (d, &ev, &er) ? "yes" : "no",
		XRenderQueryExtension (d, &ev, &er) ? "yes" : "no");
	XCloseDisplay (d);
	return 0;
}
EOC
cd $W
L="`pkg-config --cflags --libs xi xrender`"
gcc -mabi=n32 -mips4 -O2 -o xt-gcc xt.c $L -Wl,-rpath,$B/lib32
c99 -n32 -mips4 -O2 -o xt-c99 xt.c $L -rpath $B/lib32
mkdir mt
cp xt.c mt/
cat > mt/meson.build <<'EOM'
project('xt', 'c')
deps = []
foreach m : ['x11', 'xext', 'xi', 'xrender']
  deps += dependency(m)
endforeach
executable('xt', 'xt.c', dependencies: deps)
EOM
(cd mt && CC=gcc CFLAGS="-mabi=n32 -mips4" \
	LDFLAGS="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
	meson setup -Db_colorout=never _build > $W/setup.log 2>&1 ||
	{ tail -20 $W/setup.log >&2; exit 1; }
egrep "Run-time dependency" $W/setup.log
samu -C _build > $W/samu.log 2>&1 || { tail -20 $W/samu.log >&2; exit 1; })
for p in xt-gcc xt-c99 mt/_build/xt; do
	echo "$p:" `elfdump -L $p | egrep 'NEEDED|RPATH' | awk '{print $3}'`
	if [ -n "$DISPLAY" ]; then ./$p; fi
done

cd $S$B
find . \( -type f -o -type l \) -print | sort
