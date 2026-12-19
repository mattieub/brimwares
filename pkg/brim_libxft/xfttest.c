/* xfttest.c: brim_libxft check. Without a display: the library links.
 * With one: opens a font through fontconfig, measures a string, draws it
 * N times in a pixmap (no window) and counts the inked pixels; prints
 * the speed of the drawing, which goes through the core protocol when
 * the X server has no RENDER. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/time.h>
#include <X11/Xlib.h>
#include <X11/Xft/Xft.h>

static double
now (void)
{
	struct timeval t;

	gettimeofday (&t, NULL);
	return t.tv_sec + t.tv_usec / 1e6;
}

static int
test (Display *dpy, const char *name, int n)
{
	const char *s = "The quick brown fox jumps over the lazy dog 0123456789";
	int len = (int) strlen (s), scr = DefaultScreen (dpy);
	int w, h, x, y, inked = 0, i;
	unsigned long black = BlackPixel (dpy, scr);
	FcChar8 *file = NULL;
	XftFont *font;
	XftDraw *draw;
	XftColor color;
	XGlyphInfo ext;
	XImage *img;
	Pixmap pix;
	GC gc;
	double t0, t1, t2;

	font = XftFontOpenName (dpy, scr, name);
	if (font == NULL)
		return printf ("%s: no font\n", name), 1;
	FcPatternGetString (font->pattern, FC_FILE, 0, &file);
	printf ("%s: %s, height %d, advance %d\n", name, (char *) file,
		font->height, font->max_advance_width);
	XftTextExtents8 (dpy, font, (const FcChar8 *) s, len, &ext);
	w = ext.xOff + 8;
	h = font->height + 8;
	pix = XCreatePixmap (dpy, RootWindow (dpy, scr), w, h, DefaultDepth (dpy, scr));
	gc = XCreateGC (dpy, pix, 0, NULL);
	XSetForeground (dpy, gc, black);
	XFillRectangle (dpy, pix, gc, 0, 0, w, h);
	draw = XftDrawCreate (dpy, pix, DefaultVisual (dpy, scr), DefaultColormap (dpy, scr));
	XftColorAllocName (dpy, DefaultVisual (dpy, scr), DefaultColormap (dpy, scr), "white", &color);
	t0 = now ();
	XftDrawString8 (draw, &color, font, 4, 4 + font->ascent, (const FcChar8 *) s, len);
	XSync (dpy, False);
	t1 = now ();
	for (i = 0; i < n; i++)
		XftDrawString8 (draw, &color, font, 4, 4 + font->ascent, (const FcChar8 *) s, len);
	XSync (dpy, False);
	t2 = now ();
	printf ("  first string %.3f s (glyphs); then %d strings of %d characters"
		" in %.2f s: %.0f characters/s\n", t1 - t0, n, len, t2 - t1,
		n * len / (t2 - t1));
	img = XGetImage (dpy, pix, 0, 0, w, h, AllPlanes, ZPixmap);
	for (y = 0; y < h; y++)
		for (x = 0; x < w; x++)
			if (XGetPixel (img, x, y) != black)
				inked++;
	printf ("  %dx%d pixmap, %d inked pixels\n", w, h, inked);
	XDestroyImage (img);
	XftColorFree (dpy, DefaultVisual (dpy, scr), DefaultColormap (dpy, scr), &color);
	XftDrawDestroy (draw);
	XFreeGC (dpy, gc);
	XFreePixmap (dpy, pix);
	XftFontClose (dpy, font);
	return inked > 0 ? 0 : 1;
}

int
main (int argc, char **argv)
{
	Display *dpy = XOpenDisplay (NULL);
	int i, r = 0, n = argc > 1 ? atoi (argv[1]) : 100;

	printf ("Xft %d\n", XftGetVersion ());
	if (dpy == NULL)
		return printf ("no display\n"), 0;
	printf ("RENDER on the X server: %s\n", XftDefaultHasRender (dpy) ? "yes" : "no");
	for (i = 2; i < argc; i++)
		r |= test (dpy, argv[i], n);
	XCloseDisplay (dpy);
	return r;
}
