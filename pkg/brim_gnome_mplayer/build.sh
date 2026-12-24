#!/bin/sh
# build.sh: build GNOME MPlayer 1.0.9 (gnome-mplayer, a GTK 3 media
# player around MPlayer) for brim_gnome_mplayer with gcc 4.7.4
# (brim_gcc) and brim_gmake, against brim_gmtk, brim_gtk3 and brim_glib,
# after the recipe of Arch Linux (gnome-mplayer 1.0.9-11). Install it in
# stage/brim_gnome_mplayer and check it; with DISPLAY, play a movie in
# it.
set -e
V=1.0.9
D=${BRIM:-$HOME/brimbelle}
# the compilers write their temporary files in TMPDIR: keep them out of
# /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_gnome_mplayer
S=$D/stage/brim_gnome_mplayer
B=/usr/brimbelle
W=$D/build/gnome-mplayer
# GNU sed (brim_sed) first: libtool truncates its commands with the IRIX
# sed
PATH=$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
# bash for configure, and through it for libtool and the Makefiles: the
# libtool script uses +=, which the ksh of IRIX (/bin/sh) has not
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
OVERLAY="brim_gmtk brim_gtk3"
. $D/tools/overlay.sh
# the three patches of Arch, as Arch has them
ARCH="0001-Fix-incompatible-pointer-type.patch
0001-Disable-Wayland-backend-as-it-s-not-supported.patch
0001-Make-Keyboard-Shortcuts-page-scrollable.patch"

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/gnome-mplayer-$V.tar.gz | tar xf -
cd gnome-mplayer-$V
# the tarball holds the config.h of its author's build
rm -f config.h
for p in $ARCH; do
	patch -p1 < $K/$p >> $W/patch.log 2>&1 || { cat $W/patch.log >&2; exit 1; }
done
patch -p1 < $K/gnome-mplayer-$V-irix.patch >> $W/patch.log 2>&1 || { cat $W/patch.log >&2; exit 1; }

# gcc 4.7 is gnu89 by default: -std=gnu99 (with gnu89, the math.h of IRIX
#   hides round and NAN).
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   program.
# -Werror=implicit-function-declaration: a function used without its
#   declaration (missing on IRIX) stops the build.
# LDFLAGS: the run path, for the tests of configure and for the program.
# The preferences are those of brim_gmtk: a key file,
#   ~/.config/gnome-mplayer/gnome-mplayer.conf.
# --without-dbus: no D-Bus on IRIX (Arch: dbus, dbus-glib); without it,
#   each gnome-mplayer is on its own (no single instance, no MPRIS
#   remote control, no inhibition of a screen saver through D-Bus).
# --without-alsa, --without-pulseaudio: neither is on IRIX; the volume
#   is that of MPlayer (-softvol).
# --without-libnotify, --without-libgpod, --without-libmusicbrainz3,
#   --without-libgda, --disable-nautilus, --disable-nemo: none of them is
#   in brimbelle (Arch takes libnotify only).
CC="$B/gcc-4.7/bin/gcc -mabi=n32" \
CFLAGS="-mips4 -mtune=r12000 -O2 -std=gnu99 -D_SGI_MP_SOURCE -Werror=implicit-function-declaration" \
CPPFLAGS="-I$B/include" LDFLAGS="-L$OV/lib32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
$CONFIG_SHELL ./configure --prefix=$B --libdir=$B/lib32 --disable-dependency-tracking \
	--enable-gtk3 --with-gio --without-dbus --without-alsa --without-pulseaudio \
	--without-libnotify --without-libgpod --without-libmusicbrainz3 --without-libgda \
	--disable-nautilus --disable-nemo > $W/configure.log 2>&1 ||
	{ tail -30 $W/configure.log >&2; exit 1; }
egrep '^checking for (GTK|GMLIB|GMTK|GIO|X11|DBUS|XSCRNSAVER)\.\.\.|^configure: (Using|Compiling|gmlib)' $W/configure.log || true
egrep 'define (GIO_ENABLED|X11_ENABLED|ENABLE_NLS|DBUS_ENABLED|XSCRNSAVER_ENABLED|HAVE_MNTENT_H|GTK3_ENABLED) ' config.h || true
# -k: every error of the build at once
if gmake -k > $W/make.log 2>&1; then :; else
	egrep ': error:|Error [0-9]' $W/make.log | sort | uniq -c >&2
	tail -5 $W/make.log >&2
	exit 1
fi
echo "warnings: `egrep -c ': warning:' $W/make.log || true`"
# the warnings, but those of deprecated functions of GTK and GLib
egrep ': warning:' $W/make.log | egrep -v 'is deprecated' |
	sed 's/:[0-9]*:[0-9]*: warning:/: warning:/' | sort | uniq -c | sort -rn | cut -c1-200
echo "deprecated: `egrep -c 'is deprecated' $W/make.log || true`"

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
cd $S$B
# INSTALL: the generic instructions of autoconf (with /usr/local);
# gnome-control-center/default-apps: the list of media players of the
# control center of GNOME 2, which IRIX has not
rm -f share/doc/gnome-mplayer/INSTALL
rm -rf share/gnome-control-center
/usr/bin/strip bin/gnome-mplayer
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in `find . -type f -print | sort`; do
	case "`file $f`" in *ELF*) ;; *) continue ;; esac
	echo "$f:" `elfdump -L $f | egrep 'SONAME|NEEDED|RPATH' | awk '{print $3}'`
	case "`elfdump -L $f | egrep RPATH || true`" in
	*build*|*stage*|*overlay*) echo "build.sh: $f: bad run path" >&2; exit 1 ;;
	esac
done | cut -c1-300
# no path of /usr/local, Nekoware or the build in the files
for f in `find . -type f -print`; do
	if /usr/bin/strings -a $f | egrep "/usr/(local|nekoware)|$D/" > $W/paths.txt; then
		echo "build.sh: $f:" >&2; sort -u $W/paths.txt | sed 5q >&2; exit 1
	fi
done
sh $D/tools/symcheck.sh $S $OV/lib32 > $W/sym.list ||
	{ echo "build.sh: symbols that no library defines:" >&2; cat $W/sym.list >&2; exit 1; }

# the icon of the IRIX desktop (gnome-mplayer.ftr, gnome-mplayer.fti of
# mkfti.pl) and its links in the Icon Catalog (Applications and
# MediaTools pages, beside MPlayer), relative as those of IRIX
cd $S
mkdir -p usr/lib/filetype/install/iconlib
perl $K/mkfti.pl usr/lib/filetype/install/iconlib/gnome-mplayer.fti
cp $K/gnome-mplayer.ftr usr/lib/filetype/install/gnome-mplayer.ftr
chmod 644 usr/lib/filetype/install/gnome-mplayer.ftr usr/lib/filetype/install/iconlib/gnome-mplayer.fti
for p in Applications MediaTools; do
	mkdir -p usr/lib/desktop/iconcatalog/pages/C/$p
	ln -s ../../../../../../brimbelle/bin/gnome-mplayer \
		usr/lib/desktop/iconcatalog/pages/C/$p/GNOME-MPlayer
done
# the rule compiled by fftr, as the exit operation (make -u in
# /usr/lib/filetype) will: no error, no warning
T=$W/ftr
rm -rf $T
mkdir -p $T/install/iconlib $T/iconlib
cp /usr/lib/filetype/iconlib/generic.exec.open.fti /usr/lib/filetype/iconlib/generic.exec.closed.fti $T/iconlib/
cp $K/gnome-mplayer.ftr $T/install/
cp usr/lib/filetype/install/iconlib/gnome-mplayer.fti $T/install/iconlib/
if (cd $T/install && /usr/sbin/fftr gnome-mplayer.ftr -o ../gnome-mplayer.otr) > $W/fftr.out 2>&1; then :; else
	echo "build.sh: fftr:" >&2; cat $W/fftr.out >&2; exit 1
fi
if [ -s $W/fftr.out ]; then
	echo "build.sh: fftr:" >&2; cat $W/fftr.out >&2; exit 1
fi
echo "fftr: gnome-mplayer.ftr ok (`egrep -c vertex usr/lib/filetype/install/iconlib/gnome-mplayer.fti` vertices in the badge)"

# the staged program: its options, and with DISPLAY, the movie of IRIX
# (/usr/share/data/movies/sampleQT.mov) played for 15 s in a fresh home
# directory, with /usr/brimbelle/bin out of the PATH (as from the desktop:
# gnome-mplayer adds it, to find brim_mplayer)
R="_RLDN32_ROOT=$S:$D/build/overlay:/"
env $R $S$B/bin/gnome-mplayer --help-all > $W/help.txt 2>&1 ||
	{ cat $W/help.txt >&2; exit 1; }
echo "gnome-mplayer --help-all: `wc -l < $W/help.txt` lines"
M=/usr/share/data/movies/sampleQT.mov
if [ -n "$DISPLAY" ] && [ -f $M ]; then
	rm -rf $W/home
	mkdir -p $W/home
	env $R HOME=$W/home PATH=/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc:/usr/bin/X11 \
		$S$B/bin/gnome-mplayer -v $M > $W/play.log 2>&1 &
	pid=$!
	sleep 15
	ps -ef | egrep "mplayer .*sampleQT" | egrep -v "egrep|gnome-mplayer" | sed 's/^.*[0-9] mplayer /mplayer /' | cut -c1-200 || true
	/usr/bin/X11/xwininfo -root -tree | egrep -i 'gnome-mplayer|sampleQT' | sed 3q || true
	kill $pid
	sleep 2
	if kill -0 $pid 2>/dev/null; then kill -9 $pid; fi
	egrep -i 'error|critical|warning' $W/play.log | sort | uniq -c | sort -rn | sed 10q | cut -c1-200 || true
	ls -l $W/home/.config/gnome-mplayer 2>/dev/null || true
fi

cd $S$B
mkdir -p src/brim_gnome_mplayer
for p in $ARCH; do cp $K/$p src/brim_gnome_mplayer/; done
cp $D/dl/gnome-mplayer-$V.tar.gz $K/gnome-mplayer-$V-irix.patch $K/mkfti.pl src/brim_gnome_mplayer/
cd $S
find . \( -type f -o -type l \) -print | sort | egrep -v '/locale/'
echo "`find usr/brimbelle/share/locale -type f -print | wc -l` translations"
