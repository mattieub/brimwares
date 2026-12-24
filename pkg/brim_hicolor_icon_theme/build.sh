#!/bin/sh
# build.sh: install hicolor-icon-theme 0.18 (the fallback icon theme of
# the icon theme specification of freedesktop.org: its index.theme) for
# brim_hicolor_icon_theme, with Meson (brim_meson) and samu
# (brim_samurai), in stage/brim_hicolor_icon_theme. Nothing is compiled.
set -e
V=0.18
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_hicolor_icon_theme
S=$D/stage/brim_hicolor_icon_theme
B=/usr/brimbelle
W=$D/build/hicolor
PATH=$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

rm -rf $W $S
mkdir -p $W
cd $W
xz -dc $D/dl/hicolor-icon-theme-$V.tar.xz | tar xf -
cd hicolor-icon-theme-$V
meson setup --prefix=$B _build > $W/setup.log 2>&1 || { tail -20 $W/setup.log >&2; exit 1; }
meson install -C _build --destdir $S > $W/install.log 2>&1 ||
	{ tail -20 $W/install.log >&2; exit 1; }
cd $S$B
# meson makes the empty directories of every size and context; inst
# installs files only, and the packages that bring icons make their
# directories
find . -type f -print | sort
echo "`find share/icons/hicolor -type d -print | wc -l` directories (not packaged)," \
	"`egrep -c '^\[' share/icons/hicolor/index.theme` sections in index.theme"
mkdir -p src/brim_hicolor_icon_theme
cp $D/dl/hicolor-icon-theme-$V.tar.xz src/brim_hicolor_icon_theme/
