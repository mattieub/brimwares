#!/bin/sh
# build.sh: build sdl12-compat 1.2.78 for brim_sdl12compat and install it in
# stage/brim_sdl12compat. MIPSpro 7.4.4m c99, n32, MIPS IV, scheduled for
# the R12000, shared library. sdl12-compat is the SDL 1.2 API over SDL2: it
# loads libSDL2 (brim_sdl2) at run time, by its full path.
# tar, gmake and perl of brimbelle: nothing of Nekoware at build time nor
# at run time.
# CHECK=1 build.sh also builds the SDL 1.2 test programs and runs the ones
# that need no screen.
set -e
V=1.2.78
D=${BRIM:-$HOME/brimbelle}
# the compiler (MIPSpro: /tmp/ctm*) and the tests write their temporary
# files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_sdl12compat
S=$D/stage/brim_sdl12compat
B=/usr/brimbelle
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

cd $D/build
rm -rf sdl12-compat-release-$V
gzip -dc $D/dl/sdl12-compat-$V.tar.gz | tar xf -
cd sdl12-compat-release-$V
# SDL_endian.h (MIPSpro is big-endian), SDL_config.h for IRIX (alloca.h,
# no unsetenv, SDL's snprintf and iconv, X11 syswm), setenv() by putenv(),
# SDL2 loaded by its full path
/usr/sbin/patch -p1 < $K/sdl12-compat-$V-irix.patch
if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi

# The upstream build (CMake or src/Makefile.linux) compiles the one file
# src/SDL12_compat.c against the SDL2 headers only, with -D_REENTRANT,
# and links it as libSDL-1.2.so.0; done here by hand.
# -D_SGI_MP_SOURCE: errno is the errno of the thread, (*__oserror()):
#   SDL2 brings libpthread.
# -DSDL_DISABLE_IMMINTRIN_H: as the upstream build does without immintrin.h.
# -DSDL12COMPAT_SDL2_PATH: dlopen() of SDL2 by its full path (patch).
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -OPT:Olimit=0: optimize every function (Keysym20to12, one large switch,
#   is over the default limit).
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# -soname libSDL-1.2.so.1: the IRIX (libtool) numbering of SDL 1.2, as
#   libSDL2-2.0.so.1 in brim_sdl2; same ABI as libSDL-1.2.so.0 elsewhere.
# -lpthread: libpthread is loaded with the program, as with SDL 1.2 and
#   with the programs linked with libSDL2, before SDL2 is loaded.
# -init, -fini: MIPSpro has no constructor attribute; rld calls these two
#   functions (patch) to load SDL2 with the library and unload it at exit.
CC="c99 -n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_SOURCE -diag_error 1035,1196"
$CC -D_REENTRANT -D_SGI_MP_SOURCE -DNDEBUG -DSDL_DISABLE_IMMINTRIN_H -OPT:Olimit=0 \
	-DSDL12COMPAT_SDL2_PATH=\"$B/lib32/libSDL2-2.0.so.1\" \
	-I$B/include/SDL2 -c -o SDL12_compat.o src/SDL12_compat.c
# -hiddens_file: the functions of dr_mp3 (the MP3 decoder of the CD-ROM
#   emulation) and the two rld functions are not exported, as upstream
#   hides them with gcc (visibility "hidden" or static).
nm -Bg SDL12_compat.o | awk '$2 != "U" && $3 ~ /^(drmp3|SDL12COMPAT_IRIX_)/ {print $3}' > hidden.list
$CC -shared -soname libSDL-1.2.so.1 -o libSDL-1.2.so.1.78 SDL12_compat.o \
	-Wl,-init,SDL12COMPAT_IRIX_dllinit,-fini,SDL12COMPAT_IRIX_dllquit \
	-Wl,-hiddens_file,hidden.list -lpthread -lc
# (nm reads .symtab; elfdump -Dt the dynamic symbols, Other = HIDDEN)
if elfdump -Dt libSDL-1.2.so.1.78 | awk '$5 == "GLOBAL" && $6 != "HIDDEN" {print $8}' | egrep '^(drmp3|SDL12COMPAT_IRIX_)'; then
	echo "build.sh: exported" >&2; exit 1
fi
# libSDLmain.a: the dummy SDL_main of the upstream build, for programs that
# link -lSDLmain
$CC -D_REENTRANT -D_SGI_MP_SOURCE -Iinclude/SDL -c -o SDL_dummy_main.o \
	src/SDLmain/dummy/SDL_dummy_main.c
ar cr libSDLmain.a SDL_dummy_main.o

# sdl-config, sdl12_compat.pc: the upstream templates, with the IRIX flags.
# -D_REENTRANT -D_SGI_MP_SOURCE for the programs (no -D_GNU_SOURCE=1, as on
# Linux: it makes programs take IRIX for a glibc system).
SUBST="s|@CMAKE_INSTALL_PREFIX@|$B|g
s|@CMAKE_INSTALL_FULL_LIBDIR@|$B/lib32|g
s|@CMAKE_INSTALL_FULL_INCLUDEDIR@|$B/include|g
s|@PROJECT_VERSION@|$V|g
s|@SDL_CFLAGS@|-D_REENTRANT -D_SGI_MP_SOURCE|g
s|@SDL_RLD_FLAGS@ ||g
s|@SDL_LIBS@|-lSDL|g
s|@SDL_STATIC_LIBS@||g
s|@ENABLE_STATIC_TRUE@|#|g
s|@ENABLE_STATIC_FALSE@||g
s|@ENABLE_SHARED_TRUE@||g
s|@ENABLE_SHARED_FALSE@|#|g"
sed "$SUBST" sdl-config.in > sdl-config
sed "$SUBST" sdl12_compat.pc.in > sdl12_compat.pc
if grep @ sdl-config sdl12_compat.pc; then echo "build.sh: unsubstituted" >&2; exit 1; fi

rm -rf $S
mkdir -p $S$B/lib32/pkgconfig $S$B/include/SDL $S$B/bin $S$B/share/aclocal
cp libSDL-1.2.so.1.78 $S$B/lib32/
chmod 755 $S$B/lib32/libSDL-1.2.so.1.78
ln -s libSDL-1.2.so.1.78 $S$B/lib32/libSDL-1.2.so.1
ln -s libSDL-1.2.so.1 $S$B/lib32/libSDL-1.2.so
ln -s libSDL-1.2.so.1 $S$B/lib32/libSDL.so
cp libSDLmain.a $S$B/lib32/
chmod 644 $S$B/lib32/libSDLmain.a
cp include/SDL/*.h $S$B/include/SDL/
chmod 644 $S$B/include/SDL/*.h
cp sdl-config $S$B/bin/
chmod 755 $S$B/bin/sdl-config
cp sdl12_compat.pc $S$B/lib32/pkgconfig/
chmod 644 $S$B/lib32/pkgconfig/sdl12_compat.pc
# sdl.m4 and the programs ask pkg-config for sdl
ln -s sdl12_compat.pc $S$B/lib32/pkgconfig/sdl.pc
cp sdl.m4 $S$B/share/aclocal/
chmod 644 $S$B/share/aclocal/sdl.m4

# no object of the stage may use the global errno, and the programs built
# with sdl-config or sdl.pc must get _SGI_MP_SOURCE
sh $D/tools/errnocheck.sh $S > $D/build/sdl12compat-errno.list
if [ -s $D/build/sdl12compat-errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $D/build/sdl12compat-errno.list >&2; exit 1
fi
rm -f $D/build/sdl12compat-errno.list
for f in $S$B/bin/sdl-config $S$B/lib32/pkgconfig/sdl12_compat.pc; do
	if grep _SGI_MP_SOURCE $f > /dev/null; then :; else
		echo "build.sh: no _SGI_MP_SOURCE in $f" >&2; exit 1
	fi
done
mkdir -p $S$B/src/brim_sdl12compat
cp $D/dl/sdl12-compat-$V.tar.gz $K/sdl12-compat-$V-irix.patch $S$B/src/brim_sdl12compat/

if [ -n "$CHECK" ]; then sh $K/check.sh; fi
