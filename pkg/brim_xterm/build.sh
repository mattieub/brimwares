#!/bin/sh
# build.sh: build xterm 414 (Thomas Dickey) for brim_xterm with MIPSpro
# c99 and brim_gmake, against the X11 libraries of IRIX (Xaw, Xmu, Xt,
# Xext, Xpm, SM, ICE) and brim_ncurses, and install it in stage/brim_xterm.
set -e
V=414
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_xterm
S=$D/stage/brim_xterm
B=/usr/brimbelle
W=$D/build/xterm
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc:/usr/bin/X11
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/xterm-$V.tgz | tar xf -
cd xterm-$V
# main.c: XFILESEARCHPATH for the resources of brimbelle (see below)
GIT_CEILING_DIRECTORIES=$D/build git apply -p1 $K/xterm-$V-irix.patch

# Xft (FreeType) fonts with -fa or the resource faceName, by brim_libxft;
# the X server of IRIX has no RENDER extension: libXft draws through the
# core protocol. Without them, xterm uses the core X fonts, as before.
# Not setuid: no utmp entries (who does not
# list the xterm windows), as for any program installed without root.
# cf_cv_lib_part_tgetent: the termcap functions of brim_ncurses and its
# terminfo; else configure takes libtermcap.so of IRIX, a link to its old
# libcurses. No luit (neither IRIX nor brimbelle has it): the locales of
# IRIX are ASCII or Latin-1, which xterm handles itself.
CC=c99 \
CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196" \
CPPFLAGS="-I$B/include/ncursesw -I$B/include" \
cf_cv_lib_part_tgetent=-lncursesw \
PKG_CONFIG_PATH=$B/lib32/pkgconfig \
LDFLAGS="-n32 -L$B/lib32 -rpath $B/lib32" \
bash ./configure --prefix=$B --x-includes=/usr/include \
	--x-libraries=/usr/lib32 --with-app-defaults=$B/lib/X11/app-defaults \
	--enable-freetype --disable-setuid --disable-setgid \
	--disable-desktop --without-xinerama --without-pcre2 --disable-luit \
	--enable-builtin-xpms \
	> $W/configure.log 2>&1 || { tail -30 $W/configure.log >&2; exit 1; }
if egrep 'usr/local|nekoware' Makefile > /dev/null; then
	echo "build.sh: Makefile names /usr/local or Nekoware" >&2; exit 1
fi
# configure puts -L/usr/lib32 (--x-libraries) before -L$B/lib32 in
# LDFLAGS: -lfreetype would take the libfreetype.so.7 of IRIX (the
# FreeType 2.1.5 of xpdf, the same name). ld32 searches /usr/lib32 for
# n32 anyway: out of the Makefile
sed 's| -L/usr/lib32||g' Makefile > Makefile.new
mv Makefile.new Makefile
if egrep -e '-L/usr/lib32' Makefile > /dev/null; then
	echo "build.sh: -L/usr/lib32 still in the Makefile" >&2; exit 1
fi
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
./xterm -version
if elfdump -L xterm | egrep 'NEEDED.*libXft' > /dev/null; then :; else
	echo "build.sh: xterm is not linked with libXft" >&2; exit 1
fi
egrep 'freetype|Xft|xft' $W/configure.log || true

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || {
	tail -30 $W/install.log >&2; exit 1; }
cd $S$B
# Xt looks for the application defaults (XTerm, UXTerm...) in /usr/lib/X11
# only, where IRIX has those of its old xterm: xterm-$V-irix.patch puts
# $B/lib/X11 first in XFILESEARCHPATH, in main() (a script would change
# WM_COMMAND, by which the IRIX desktop finds the icon of a running xterm).
# The pty of IRIX starts with intr = DEL (ldterm); IRIX sets ^C in the
# .profile of a login shell only, not run in xterm: ^C in the resources.
cat >> lib/X11/app-defaults/XTerm <<'EOR'

! brimbelle: the pty of IRIX starts with intr = DEL; ^C as on the
! console (stty intr '^C' of /etc/stdprofile, for login shells only)
*ttyModes: intr ^c
EOR
# the freedesktop icons serve no IRIX desktop (the window icon is built
# in, --enable-builtin-xpms); koi8rxterm needs luit and
# a KOI8-R locale, which IRIX does not have
rm -rf share/pixmaps share/icons share/applications
rm -f bin/koi8rxterm share/man/man1/koi8rxterm.1 lib/X11/app-defaults/KOI8RXTerm*
# uxterm runs the xterm of brimbelle, not the first in PATH (IRIX has one)
sed "s,XTERM_PROGRAM=xterm},XTERM_PROGRAM=$B/bin/xterm}," bin/uxterm > bin/uxterm.new
mv bin/uxterm.new bin/uxterm
chmod 755 bin/uxterm
# the icon of the IRIX desktop (xterm.ftr, and xterm.fti made from the
# logo of xterm by mkfti-xterm.pl) and its link in the Icon Catalog
# (Desktop Tools page, beside xwsh, and Applications page), relative as
# the others there (a link takes its type from its own name:
# glob("xterm"))
mkdir -p $S/usr/lib/filetype/install/iconlib
cp $K/xterm.ftr $S/usr/lib/filetype/install/xterm.ftr
cp $K/xterm.fti $S/usr/lib/filetype/install/iconlib/xterm.fti
chmod 644 $S/usr/lib/filetype/install/xterm.ftr $S/usr/lib/filetype/install/iconlib/xterm.fti
for p in DesktopTools Applications; do
	mkdir -p $S/usr/lib/desktop/iconcatalog/pages/C/$p
	ln -s ../../../../../../brimbelle/bin/xterm \
		$S/usr/lib/desktop/iconcatalog/pages/C/$p/xterm
done
# the rule compiled as /usr/lib/filetype would, with the icons it includes
T=$W/ftr
rm -rf $T
mkdir -p $T/install/iconlib $T/iconlib
cp /usr/lib/filetype/iconlib/generic.exec.open.fti /usr/lib/filetype/iconlib/generic.exec.closed.fti $T/iconlib/
cp $K/xterm.ftr $T/install/
cp $K/xterm.fti $T/install/iconlib/
if (cd $T/install && /usr/sbin/fftr xterm.ftr -o ../xterm.otr) > $W/fftr.out 2>&1; then :; else
	echo "build.sh: fftr:" >&2; cat $W/fftr.out >&2; exit 1
fi
if [ -s $W/fftr.out ]; then
	echo "build.sh: fftr:" >&2; cat $W/fftr.out >&2; exit 1
fi
cd $S$B
strip bin/xterm bin/resize
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
elfdump -Dl bin/xterm | egrep 'lib'
find . \( -type f -o -type l \) -print | sort
mkdir -p src/brim_xterm
cp $D/dl/xterm-$V.tgz $K/mkfti-xterm.pl src/brim_xterm/
cp $K/xterm-$V-irix.patch src/brim_xterm/
