#!/bin/sh
# check.sh: build the SDL 1.2 test programs of sdl12-compat against the
# staged headers and library (and the installed brim_sdl2), and run the
# ones that need no screen, with the dummy video and audio drivers.
# Called by build.sh when CHECK is set; output in build/sdl12compat-check.log.
V=1.2.78
D=${BRIM:-$HOME/brimbelle}
S=$D/stage/brim_sdl12compat
B=/usr/brimbelle
T=$D/build/sdl12-compat-release-$V/test
O=$D/build/sdl12compat-tests
L=$D/build/sdl12compat-check.log
rm -rf $O; mkdir -p $O
cd $O
# the flags of sdl-config --cflags, and the staged library
CC="c99 -n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_SOURCE -diag_error 1035,1196 -I$S$B/include/SDL -D_REENTRANT -D_SGI_MP_SOURCE"
LIBS="-L$S$B/lib32 -rpath $S$B/lib32 -lSDL -lm"
SDL_VIDEODRIVER=dummy; SDL_AUDIODRIVER=dummy; export SDL_VIDEODRIVER SDL_AUDIODRIVER
: > $L
TESTS="testver testplatform testerror testthread testsem testtimer testfile testcdrom testvidinfo testkeys testiconv"
for t in $TESTS; do
	$CC -o $O/$t $T/$t.c $LIBS >> $L 2>&1 || echo "BUILD FAIL $t" >> $L
done
# modes (new in 1.2.78-2): SDL_SetVideoMode() in turn through the direct
# window surface and the renderer (sizes, depths, a window resized,
# fullscreen), fill, update and read back; then all through the renderer
# (SDL12COMPAT_DIRECT_SURFACE=0)
cat > $O/modes.c <<'EOF'
/* modes.c: SDL_SetVideoMode() in turn through the direct window surface
   and the renderer of sdl12-compat, with the dummy driver: fill, update
   (one rectangle, more than 16, the whole screen) and read back. A YUV
   overlay tells the mode: it fails on the direct window surface. */
#include <stdio.h>
#include <string.h>
#include "SDL.h"

static Uint32 getpixel(SDL_Surface *s, int x, int y)
{
	Uint8 *p = (Uint8 *) s->pixels + y * s->pitch + x * s->format->BytesPerPixel;
	switch (s->format->BytesPerPixel) {
	case 1: return *p;
	case 2: return *(Uint16 *) p;
	case 4: return *(Uint32 *) p;
	default: return (p[0] << 16) | (p[1] << 8) | p[2];
	}
}

int main(int argc, char *argv[])
{
	static const struct { int w, h, bpp; Uint32 flags; const char *what; } m[] = {
		{ 320, 240, 32, SDL_SWSURFACE, "window" },
		{ 400, 300, 32, SDL_SWSURFACE | SDL_RESIZABLE, "same window, resized" },
		{ 320, 240, 16, SDL_SWSURFACE, "16 bpp" },
		{ 320, 240, 32, SDL_SWSURFACE, "32 bpp again" },
		{ 320, 240, 8, SDL_SWSURFACE | SDL_HWPALETTE, "8 bpp" },
		{ 320, 240, 32, SDL_SWSURFACE | SDL_FULLSCREEN, "fullscreen" },
		{ 640, 480, 32, SDL_SWSURFACE, "window" },
		{ 640, 480, 0, SDL_SWSURFACE, "bpp of the display" }
	};
	int i, k, bad = 0;

	if (SDL_Init(SDL_INIT_VIDEO) < 0) {
		printf("SDL_Init: %s\n", SDL_GetError());
		return 1;
	}
	for (i = 0; i < (int) (sizeof m / sizeof m[0]); i++) {
		SDL_Surface *s = SDL_SetVideoMode(m[i].w, m[i].h, m[i].bpp, m[i].flags);
		SDL_Overlay *ov;
		SDL_Rect r, rs[20];
		SDL_Event ev;
		Uint32 bg, red;
		const char *mode;
		int ok;

		if (!s) {
			printf("%dx%d %d bpp %s: SDL_SetVideoMode: %s\n", m[i].w, m[i].h, m[i].bpp, m[i].what, SDL_GetError());
			bad++;
			continue;
		}
		ov = SDL_CreateYUVOverlay(16, 16, SDL_YV12_OVERLAY, s);
		if (ov) {
			mode = "renderer";
			SDL_FreeYUVOverlay(ov);
		} else {
			mode = strstr(SDL_GetError(), "DIRECT_SURFACE") ? "direct" : SDL_GetError();
		}
		bg = SDL_MapRGB(s->format, 0x12, 0x34, 0x56);
		red = SDL_MapRGB(s->format, 0xff, 0, 0);
		SDL_FillRect(s, NULL, bg);
		SDL_Flip(s);
		r.x = 10; r.y = 10; r.w = 50; r.h = 20;
		SDL_FillRect(s, &r, red);
		SDL_UpdateRect(s, 10, 10, 50, 20);
		for (k = 0; k < 20; k++) {
			rs[k].x = 100 + k * 5; rs[k].y = 50; rs[k].w = 3; rs[k].h = 3;
			SDL_FillRect(s, &rs[k], red);
		}
		SDL_UpdateRects(s, 20, rs);
		while (SDL_PollEvent(&ev)) {
		}
		SDL_LockSurface(s);
		ok = (s->pixels != NULL) && getpixel(s, 5, 5) == bg && getpixel(s, 20, 15) == red &&
		     getpixel(s, 101, 51) == red && getpixel(s, 104, 51) == bg &&
		     getpixel(s, s->w - 1, s->h - 1) == bg;
		SDL_UnlockSurface(s);
		printf("%dx%d %2d bpp %-22s %-8s %dx%d %d bpp R %08x pitch %d: %s\n",
		       m[i].w, m[i].h, m[i].bpp, m[i].what, mode, s->w, s->h,
		       s->format->BitsPerPixel, (unsigned) s->format->Rmask, s->pitch, ok ? "ok" : "BAD");
		if (!ok) {
			bad++;
		}
	}
	SDL_Quit();
	printf("%s\n", bad ? "FAILED" : "all ok");
	return bad != 0;
}
EOF
$CC -o $O/modes $O/modes.c $LIBS >> $L 2>&1 || echo "BUILD FAIL modes" >> $L
# run from the test directory: testiconv reads utf8.txt
cd $T
for t in $TESTS; do
	[ -x $O/$t ] || continue
	case $t in
	testsem) a=2 ;;
	testiconv) a=utf8.txt ;;
	*) a= ;;
	esac
	echo "=== $t $a" >> $L
	$O/$t $a >> $L 2>&1; echo "rc=$?" >> $L
done
if [ -x $O/modes ]; then
	echo "=== modes" >> $L
	$O/modes >> $L 2>&1; echo "rc=$?" >> $L
	echo "=== modes SDL12COMPAT_DIRECT_SURFACE=0" >> $L
	SDL12COMPAT_DIRECT_SURFACE=0 $O/modes >> $L 2>&1; echo "rc=$?" >> $L
fi
egrep "^===|^rc=|BUILD FAIL" $L
