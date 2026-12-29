/* rsvgsum: draw SVG files with librsvg at 32x32 and print a hash of the
 * pixels of each ("FILE HASH", or "FILE ERROR message"); the files are
 * the arguments, or without any the lines of the standard input. With
 * -s OUT.png FILE..., draw them instead at 48 pixels side by side on
 * white into OUT.png (a contact sheet). */
#include <stdio.h>
#include <string.h>
#include <librsvg/rsvg.h>

static int
draw (const char *f, cairo_t *cr, int x, int size)
{
	RsvgHandle *h;
	RsvgDimensionData dim;
	GError *e = NULL;

	h = rsvg_handle_new_from_file (f, &e);
	if (h == NULL) {
		printf ("%s ERROR %s\n", f, e->message);
		g_error_free (e);
		return 0;
	}
	rsvg_handle_get_dimensions (h, &dim);
	cairo_save (cr);
	cairo_translate (cr, x, 0);
	cairo_scale (cr, (double) size / dim.width, (double) size / dim.height);
	rsvg_handle_render_cairo (h, cr);
	cairo_restore (cr);
	g_object_unref (h);
	return 1;
}

static void
sum (const char *f)
{
	cairo_surface_t *s;
	cairo_t *cr;
	unsigned char *d;
	unsigned int hash = 2166136261u;
	int j, n;

	s = cairo_image_surface_create (CAIRO_FORMAT_ARGB32, 32, 32);
	cr = cairo_create (s);
	if (draw (f, cr, 0, 32)) {
		cairo_surface_flush (s);
		d = cairo_image_surface_get_data (s);
		n = cairo_image_surface_get_stride (s) * 32;
		for (j = 0; j < n; j++)
			hash = (hash ^ d[j]) * 16777619u;
		printf ("%s %08x\n", f, hash);
	}
	cairo_destroy (cr);
	cairo_surface_destroy (s);
}

int
main (int argc, char **argv)
{
	int i;

	if (argc > 2 && strcmp (argv[1], "-s") == 0) {
		int n = argc - 3;
		cairo_surface_t *s;
		cairo_t *cr;

		s = cairo_image_surface_create (CAIRO_FORMAT_RGB24, n * 56 + 8, 64);
		cr = cairo_create (s);
		cairo_set_source_rgb (cr, 1, 1, 1);
		cairo_paint (cr);
		cairo_translate (cr, 8, 8);
		for (i = 0; i < n; i++)
			draw (argv[i + 3], cr, i * 56, 48);
		cairo_destroy (cr);
		cairo_surface_write_to_png (s, argv[2]);
		cairo_surface_destroy (s);
		return 0;
	}
	if (argc == 1) {
		char line[4096];

		while (fgets (line, sizeof line, stdin) != NULL) {
			line[strcspn (line, "\n")] = '\0';
			if (line[0] != '\0')
				sum (line);
		}
	}
	for (i = 1; i < argc; i++)
		sum (argv[i]);
	return 0;
}
