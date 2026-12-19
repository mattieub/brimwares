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
if [ -f $K/xterm-$V-irix.patch ]; then
	GIT_CEILING_DIRECTORIES=$D/build git apply -p1 $K/xterm-$V-irix.patch
fi

# The X server of IRIX has no RENDER extension: no Xft (FreeType) fonts,
# xterm uses the core X fonts. Not setuid: no utmp entries (who does not
# list the xterm windows), as for any program installed without root.
# cf_cv_lib_part_tgetent: the termcap functions of brim_ncurses and its
# terminfo; else configure takes libtermcap.so of IRIX, a link to its old
# libcurses. No luit (neither IRIX nor brimbelle has it): the locales of
# IRIX are ASCII or Latin-1, which xterm handles itself.
CC=c99 \
CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196" \
CPPFLAGS="-I$B/include/ncursesw -I$B/include" \
cf_cv_lib_part_tgetent=-lncursesw \
LDFLAGS="-n32 -L$B/lib32 -rpath $B/lib32" \
bash ./configure --prefix=$B --x-includes=/usr/include \
	--x-libraries=/usr/lib32 --with-app-defaults=$B/lib/X11/app-defaults \
	--disable-freetype --disable-setuid --disable-setgid \
	--disable-desktop --without-xinerama --without-pcre2 --disable-luit \
	> $W/configure.log 2>&1 || { tail -30 $W/configure.log >&2; exit 1; }
if egrep 'usr/local|nekoware' Makefile > /dev/null; then
	echo "build.sh: Makefile names /usr/local or Nekoware" >&2; exit 1
fi
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
./xterm -version

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || {
	tail -30 $W/install.log >&2; exit 1; }
cd $S$B
# Xt looks for the application defaults (XTerm, UXTerm...) in /usr/lib/X11
# only, where IRIX has those of its old xterm: bin/xterm is a script that
# puts $B/lib/X11 first in XFILESEARCHPATH, then the path of IRIX, and
# runs the program, installed in libexec/xterm.
mkdir -p libexec/xterm
mv bin/xterm libexec/xterm/xterm
I=/usr/lib/X11
cat > bin/xterm <<EOS
#!/bin/sh
# xterm of brimbelle: its resources are in $B/lib/X11/app-defaults,
# where the Xt of IRIX does not look; the path of IRIX follows (once: the
# shell in xterm gets XFILESEARCHPATH).
case ":\$XFILESEARCHPATH:" in
*:$B/lib/X11/%T/%N%S:*) ;;
*) XFILESEARCHPATH=$B/lib/X11/%T/%N%C%S:$B/lib/X11/%T/%N%S\${XFILESEARCHPATH:+:\$XFILESEARCHPATH}:$I/%L/%T/%N%C%S:$I/%l/%T/%N%C%S:$I/%T/%N%C%S:$I/%L/%T/%N%S:$I/%l/%T/%N%S:$I/%T/%N%S
   export XFILESEARCHPATH ;;
esac
exec $B/libexec/xterm/xterm "\$@"
EOS
chmod 755 bin/xterm
# The pty of IRIX starts with intr = DEL (ldterm); IRIX sets ^C in the
# .profile of a login shell only, not run in xterm: ^C in the resources.
cat >> lib/X11/app-defaults/XTerm <<'EOR'

! brimbelle: the pty of IRIX starts with intr = DEL; ^C as on the
! console (stty intr '^C' of /etc/stdprofile, for login shells only)
*ttyModes: intr ^c
EOR
# the freedesktop icons serve no IRIX desktop; koi8rxterm needs luit and
# a KOI8-R locale, which IRIX does not have
rm -rf share/pixmaps share/icons share/applications
rm -f bin/koi8rxterm share/man/man1/koi8rxterm.1 lib/X11/app-defaults/KOI8RXTerm*
# uxterm runs the xterm of brimbelle, not the first in PATH (IRIX has one)
sed "s,XTERM_PROGRAM=xterm},XTERM_PROGRAM=$B/bin/xterm}," bin/uxterm > bin/uxterm.new
mv bin/uxterm.new bin/uxterm
chmod 755 bin/uxterm
strip libexec/xterm/xterm bin/resize
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
elfdump -Dl libexec/xterm/xterm | egrep 'lib'
find . \( -type f -o -type l \) -print | sort
mkdir -p src/brim_xterm
cp $D/dl/xterm-$V.tgz src/brim_xterm/
if [ -f $K/xterm-$V-irix.patch ]; then cp $K/xterm-$V-irix.patch src/brim_xterm/; fi
