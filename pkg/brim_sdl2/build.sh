#!/bin/sh
# build.sh: build SDL2 2.32.8 for brim_sdl2 and install it in stage/brim_sdl2.
# MIPSpro 7.4.4m c99, n32, MIPS IV, scheduled for the R12000, shared library.
# Video: X11 + GLX (OpenGL 1.x). Audio: IRIX Audio Library (libaudio).
# bash, GNU sed, tar and gmake of brimbelle: nothing of Nekoware at build
# time nor at run time.
# CHECK=1 build.sh also builds the test programs and runs the automated ones.
set -e
V=2.32.8
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_sdl2
S=$D/stage/brim_sdl2
B=/usr/brimbelle
# GNU sed (brim_sed) first: libtool truncates its commands with the IRIX sed
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
PKG_CONFIG_PATH=$B/lib32/pkgconfig; PKG_CONFIG_LIBDIR=$B/lib32/pkgconfig
export PKG_CONFIG_PATH PKG_CONFIG_LIBDIR

cd $D/build
rm -rf SDL2-$V
gzip -dc $D/dl/SDL2-$V.tar.gz > SDL2-$V.tar
tar xf SDL2-$V.tar
rm SDL2-$V.tar
cd SDL2-$V
# irix host, IRIX audio driver, MIPSpro atomics and barriers, CLOCK_SGI_CYCLE,
# no unsetenv(); configure is patched along with configure.ac (no autoconf)
/usr/sbin/patch -p1 < $K/SDL2-$V-irix.patch
if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi

# ac_cv_func__ltoa/_ultoa=no: the IRIX libc exports undeclared internal
#   _ltoa/_ultoa that have nothing to do with the Windows ones.
# ac_cv_func_vsnprintf=no: the IRIX vsnprintf is pre-C99 (returns -1 for a
#   size of 0, so SDL_GetError would return NULL); SDL uses its own.
# ac_cv_func_vsscanf=no: the IRIX vsscanf is pre-C99 too (no %zu, %lld...).
# --disable-system-iconv: the IRIX iconv knows neither WCHAR_T, UTF-32,
#   ISO-8859-1 nor ASCII, which SDL uses; SDL's own iconv handles them.
# -diag_error 1035: MIPSpro only warns on #error, which fools configure tests
# -diag_error 1196: implicit declarations are errors
# --disable-misc: SDL_OpenURL needs unsetenv(), which IRIX lacks.
# --disable-hidapi: needs libusb or Linux hidraw.
# --disable-power: no IRIX backend (an empty table MIPSpro refuses);
#   SDL_GetPowerInfo() then reports SDL_POWERSTATE_UNKNOWN.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# _SGI_MP_SOURCE (errno of the thread in every file) comes from the irix
#   case of the pthread flags in the patched configure, which also puts it
#   in sdl2-config --cflags and sdl2.pc for the programs that use SDL.
mkdir build
cd build
CONFIG_SHELL=$B/bin/bash MAKE=gmake \
CC=c99 CPP="c99 -E" \
ac_cv_func__ltoa=no ac_cv_func__ultoa=no ac_cv_func_vsnprintf=no ac_cv_func_vsscanf=no \
CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_SOURCE -diag_error 1035,1196" \
LDFLAGS="-n32" \
	$B/bin/bash ../configure --prefix=$B --libdir=$B/lib32 \
	--enable-shared --disable-static --disable-dependency-tracking \
	--disable-hidapi --disable-misc --disable-power --disable-system-iconv \
	--disable-video-vulkan --disable-video-opengles \
	--disable-video-opengles1 --disable-video-opengles2 \
	--disable-video-wayland --disable-video-kmsdrm --disable-video-directfb \
	--disable-video-offscreen \
	--disable-alsa --disable-pulseaudio --disable-pipewire --disable-jack \
	--disable-esd --disable-arts --disable-nas --disable-sndio \
	--disable-libsamplerate --disable-oss --disable-libudev --disable-dbus \
	--disable-ime --disable-ibus --disable-fcitx \
	--disable-assembly --disable-altivec --disable-sse --disable-mmx --disable-3dnow
gmake

rm -rf $S
gmake install DESTDIR=$S
rm -f $S$B/lib32/*.la
# libtool installs them 0644; IRIX shared objects are usually 0755
chmod 755 $S$B/lib32/lib*.so.*.*
# no object of the stage may use the global errno, and the programs
# built with sdl2-config or sdl2.pc must get _SGI_MP_SOURCE
sh $D/tools/errnocheck.sh $S > $D/build/sdl2-errno.list
if [ -s $D/build/sdl2-errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $D/build/sdl2-errno.list >&2; exit 1
fi
rm -f $D/build/sdl2-errno.list
for f in $S$B/bin/sdl2-config $S$B/lib32/pkgconfig/sdl2.pc; do
	if grep _SGI_MP_SOURCE $f > /dev/null; then :; else
		echo "build.sh: no _SGI_MP_SOURCE in $f" >&2; exit 1
	fi
done
mkdir -p $S$B/src/brim_sdl2
cp $D/dl/SDL2-$V.tar.gz $K/SDL2-$V-irix.patch $S$B/src/brim_sdl2/

if [ -n "$CHECK" ]; then sh $K/check.sh; fi
