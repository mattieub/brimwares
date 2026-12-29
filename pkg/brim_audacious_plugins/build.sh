#!/bin/sh
# build.sh: build the plugins of Audacious 4.6.2 (audacious-plugins) for
# brim_audacious_plugins with Meson (brim_meson), samu (brim_samurai)
# and gcc 9.5.0 (brim_gcc9), as brim_audacious: the GTK 3 interfaces,
# the input plugins of the codecs of brimbelle, the SDL 2 output (whose
# IRIX driver plays through the Audio Library), the effects and the
# playlist formats. Install it in stage/brim_audacious_plugins and check
# it.
# "build.sh again": build again in the tree of the last run, after a
# change of the IRIX patch (see brim_audacious/build.sh).
set -e
V=4.6.2
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_audacious_plugins
S=$D/stage/brim_audacious_plugins
B=/usr/brimbelle
W=$D/build/audacious_plugins
P=audacious-plugins-$V
# gcc of brim_gcc9; ar is the GNU ar of brim_gcc (gcc-ar of GCC 9 needs
# the LTO plugin, which brim_gcc9 has not)
PATH=$B/gcc-9/bin:$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
A=
[ "$1" = again ] && A=1
# the packages that may be built but not installed yet
OVERLAY="brim_audacious brim_flac brim_libsndfile brim_neon"
if [ -n "$A" ]; then
	# the build tree depends on the files of the overlay of its first run:
	# the same overlay again, from stages that have not changed since
	if [ ! -f $W/setup.log ] || [ ! -d $W/$P/_build ]; then
		echo "build.sh: again: no build tree" >&2; exit 1
	fi
	for p in $OVERLAY; do
		if [ -d $D/stage/$p ] &&
		    find $D/stage/$p -newer $W/setup.log -print | grep . > /dev/null; then
			echo "build.sh: again: stage/$p changed since the first run" >&2; exit 1
		fi
	done
	OVERLAY_FORCE=1
fi
. $D/tools/overlay.sh
# the plugins go in the plugin_dir of audacious.pc, which overlay.sh has
# moved into the overlay with the prefix: back to /usr/brimbelle
if [ -f $OV/lib32/pkgconfig/audacious.pc ]; then
	perl -pi -e "s|^plugin_dir=.*|plugin_dir=$B/lib32/audacious|" $OV/lib32/pkgconfig/audacious.pc
fi
# rld searches the RPATH (/usr/brimbelle/lib32) before
# LD_LIBRARYN32_PATH: the stages of the overlay go first in its root path
# for the programs run below
R=
for p in $OVUSED; do R="$R$D/stage/$p:"; done
R="$R/"

if [ -n "$A" ]; then
	rm -rf $W/fresh
	mkdir $W/fresh
	cd $W/fresh
	bzip2 -dc $D/dl/$P.tar.bz2 | tar xf -
	cd $P
	if [ -f $K/$P-irix.patch ]; then
		/usr/sbin/patch -p1 -s < $K/$P-irix.patch
		find . -name "*.orig" -print | xargs rm -f
	fi
	if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi
	for f in `find . -type f -print`; do
		if cmp -s $f $W/$P/$f; then :; else
			echo "build.sh: again: $f"
			mkdir -p `dirname $W/$P/$f`
			cp $f $W/$P/$f
		fi
	done
	cd $W/$P
	rm -rf $W/fresh
else
rm -rf $W
mkdir -p $W
cd $W
bzip2 -dc $D/dl/$P.tar.bz2 | tar xf -
cd $P
# The IRIX patch: src/hotkey/plugin.cc takes the keysyms of the media
# keys from X11/XF86keysym.h, which IRIX has not: defined there when the
# header is missing (no SGI key gives them: the default hotkeys bind
# nothing, the keys are chosen in the preferences); src/hotkey/grab.cc
# includes X11/keysym.h for XK_Num_Lock, which no other header of IRIX
# brings; src/xsf/desmume/mem.h: on a big-endian host, T1ReadQuad()
# shifted bytes as int by up to 56 bits (gcc: "left shift count >= width
# of type"), losing the four high ones: made 64-bit first;
# src/sdlout/sdlout.cc asked SDL 2 for AUDIO_S16 (little-endian) for
# samples in native byte order: AUDIO_S16SYS (on IRIX, SDL swapped every
# sample for the irix driver: noise only).
if [ -f $K/$P-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/$P-irix.patch
	find . -name "*.orig" -print | xargs rm -f
fi

# -D_SGI_MP_SOURCE, -I$B/include, -Doptimization=2: as brim_audacious.
# -Dqt=false: no Qt in brimbelle. -Dmpris2=false: no session bus.
# -Dlyrics=false: it needs json-glib. -Dwavpack=false: WavPack is not in
# brimbelle. -Dneon=true: the HTTP and HTTPS transport (brim_neon), for
# the internet radios and the files of web servers. The other plugins
# whose library is missing (libcdio, FluidSynth, FFmpeg, libsamplerate...)
# are left out by meson.build itself.
F="-mabi=n32 -mips4 -mtune=r12000 -D_SGI_MP_SOURCE -I$B/include"
CC=gcc CXX=g++ AR=$B/gcc-4.7/bin/ar CFLAGS="$F" CXXFLAGS="$F" \
LDFLAGS="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
meson setup --prefix=$B --libdir=lib32 --wrap-mode=nodownload \
	-Doptimization=2 -Ddebug=false -Db_colorout=never \
	-Dqt=false -Dgtk=true -Dmpris2=false -Dlyrics=false \
	-Dneon=true -Dwavpack=false \
	_build > $W/setup.log 2>&1 || { tail -30 $W/setup.log >&2; exit 1; }
# the summary of meson.build: which plugins are built
sed -n "/^audacious-plugins /,\$p" $W/setup.log | egrep -v "^ *\$" || true
fi
meson compile -C _build > $W/make.log 2>&1 || { tail -40 $W/make.log >&2; exit 1; }
echo "warnings: `grep -c 'warning:' $W/make.log || true`"

rm -rf $S
meson install -C _build --destdir $S > $W/install.log 2>&1 ||
	{ tail -30 $W/install.log >&2; exit 1; }
cd $S$B
if [ -d $S/usr/people ]; then
	echo "build.sh: files installed under the overlay" >&2; exit 1
fi
find lib32/audacious -name '*.so' -print | sort > $W/plugins.list
echo "plugins: `wc -l < $W/plugins.list`"
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in `cat $W/plugins.list`; do
	case "`elfdump -L $f | egrep RPATH || true`" in
	*build*|*stage*|*overlay*|*gcc-*) echo "build.sh: $f: bad run path" >&2; exit 1 ;;
	*$B/lib32*) ;;
	*) echo "build.sh: $f: no RPATH $B/lib32" >&2; exit 1 ;;
	esac
done
# symbols that no library defines (a C function declared without
# extern "C" links as a C++ name, see brim_audacious/build.sh): the
# libraries of Audacious, libFLAC and libsndfile from the overlay
sh $D/tools/symcheck.sh $S $OV/lib32 > $W/sym.list ||
	{ echo "build.sh: symbols that no library defines:" >&2; cat $W/sym.list >&2; exit 1; }
mkdir -p src/brim_audacious_plugins
cp $D/dl/$P.tar.bz2 src/brim_audacious_plugins/
if [ -f $K/$P-irix.patch ]; then cp $K/$P-irix.patch src/brim_audacious_plugins/; fi
echo "root path for the tests: _RLDN32_ROOT=$S:$R"
