/* gotest.c: a test of the installed (or staged) GOffice, for
   brim_goffice: the plot plugins loaded from PLUGINDIR, a chart of two
   plots (an XY line of 5 points and a pie of 3 values, in two charts of
   one graph) drawn into chart.png and chart.svg (cairo), number and date
   formats, subnormal numbers read by go_strtod, and a linear
   regression.
   Usage: gotest PLUGINDIR. Prints one line per check, then
   "all passed" or "FAILED". */
#include <goffice/goffice.h>
#include <cairo.h>
#include <cairo-svg.h>
#include <stdio.h>
#include <string.h>
#include <math.h>

static int failed;

static void
check (char const *what, int ok)
{
	printf ("%s: %s\n", what, ok ? "ok" : "FAILED");
	if (!ok)
		failed = 1;
}

static void
check_format (char const *xl, double v, char const *want)
{
	GOFormat *fmt = go_format_new_from_XL (xl);
	char *got = go_format_value (fmt, v);
	char what[200];

	snprintf (what, sizeof what, "format \"%s\" of %g: \"%s\"", xl, v,
		  got ? got : "(null)");
	check (what, got != NULL && strcmp (got, want) == 0);
	g_free (got);
	go_format_unref (fmt);
}

/* the number that go_strtod reads from S, compared bit for bit (not as
   doubles: IRIX starts the programs with the FS bit of the FPU set, and
   the subnormal numbers would compare as 0) */
static void
check_strtod (char const *s, guint64 want)
{
	double d = go_strtod (s, NULL);
	guint64 bits;
	char what[100];

	memcpy (&bits, &d, sizeof bits);
	snprintf (what, sizeof what, "go_strtod (\"%s\"): %llu", s,
		  (unsigned long long) bits);
	check (what, bits == want);
}

static GogPlot *
add_plot (GogChart *chart, char const *family_name, char const *type_name)
{
	GogPlotFamily *family = gog_plot_family_by_name (family_name);
	GogPlotType *type;
	GogPlot *plot;

	if (family == NULL)
		return NULL;
	type = g_hash_table_lookup (family->types, type_name);
	if (type == NULL)
		return NULL;
	plot = gog_plot_new_by_type (type);
	if (plot == NULL)
		return NULL;
	gog_object_add_by_name (GOG_OBJECT (chart), "Plot", GOG_OBJECT (plot));
	return plot;
}

static GogSeries *
add_series (GogPlot *plot, int dx, double const *x, int dy,
	    double const *y, unsigned n)
{
	GogSeries *series = gog_plot_new_series (plot);

	if (x != NULL)
		gog_series_set_dim (series, dx,
				    go_data_vector_val_new_copy (x, n), NULL);
	gog_series_set_dim (series, dy, go_data_vector_val_new_copy (y, n), NULL);
	gog_object_request_update (GOG_OBJECT (series));
	gog_object_update (GOG_OBJECT (series));
	return series;
}

static int
render (GogGraph *graph, cairo_surface_t *surface, double w, double h)
{
	cairo_t *cr = cairo_create (surface);
	GogRenderer *renderer = gog_renderer_new (graph);
	int ok;

	cairo_set_source_rgb (cr, 1., 1., 1.);
	cairo_paint (cr);
	ok = gog_renderer_render_to_cairo (renderer, cr, w, h);
	g_object_unref (renderer);
	cairo_destroy (cr);
	return ok;
}

int
main (int argc, char **argv)
{
	static double const xs[] = { 1., 2., 3., 4., 5. };
	static double const ys[] = { 3., 5., 7., 9., 11. };	/* y = 2x + 1 */
	static double const pie[] = { 50., 30., 20. };
	double const w = 640., h = 320.;
	double res[2];
	double *xss[1];
	GSList *dirs = NULL;
	GogGraph *graph;
	GogChart *c1, *c2;
	GogPlot *xy, *pp;
	cairo_surface_t *surface;
	unsigned char *px;
	int stride, x, y, colored = 0, ok;
	GORegressionResult r;

	if (argc != 2) {
		fprintf (stderr, "usage: gotest PLUGINDIR\n");
		return 2;
	}
	libgoffice_init ();
	dirs = g_slist_append (dirs, g_strdup (argv[1]));
	go_plugins_init (NULL, NULL, NULL, dirs, TRUE,
			 GO_TYPE_PLUGIN_LOADER_MODULE);
	check ("plot families loaded",
	       g_hash_table_size ((GHashTable *) gog_plot_families ()) > 0);

	/* the chart */
	graph = GOG_GRAPH (g_object_new (GOG_TYPE_GRAPH, NULL));
	gog_graph_set_size (graph, w, h);
	c1 = GOG_CHART (gog_object_add_by_name (GOG_OBJECT (graph), "Chart", NULL));
	c2 = GOG_CHART (gog_object_add_by_name (GOG_OBJECT (graph), "Chart", NULL));
	gog_chart_set_position (c1, 0, 0, 1, 1);
	gog_chart_set_position (c2, 1, 0, 1, 1);
	xy = add_plot (c1, "XY", "XY Lines");
	pp = add_plot (c2, "Pie", "Pie");
	check ("XY Lines plot", xy != NULL);
	check ("Pie plot", pp != NULL);
	if (xy != NULL) {
		GogSeries *s = add_series (xy, 0, xs, 1, ys, 5);
		check ("XY series of 5 points", gog_series_num_elements (s) == 5);
	}
	if (pp != NULL) {
		GogSeries *s = add_series (pp, 0, NULL, 1, pie, 3);
		check ("pie series of 3 values", gog_series_num_elements (s) == 3);
	}
	gog_object_update (GOG_OBJECT (graph));

	surface = cairo_image_surface_create (CAIRO_FORMAT_RGB24, (int) w, (int) h);
	ok = render (graph, surface, w, h);
	cairo_surface_flush (surface);
	/* the pixels that are neither white, black nor grey: the colours of
	   the line and of the slices */
	px = cairo_image_surface_get_data (surface);
	stride = cairo_image_surface_get_stride (surface);
	for (y = 0; y < (int) h; y++)
		for (x = 0; x < (int) w; x++) {
			guint32 p = *(guint32 *) (px + y * stride + 4 * x);
			int R = (p >> 16) & 0xff, G = (p >> 8) & 0xff, B = p & 0xff;
			int mx = MAX (R, MAX (G, B)), mn = MIN (R, MIN (G, B));
			if (mx - mn > 60)
				colored++;
		}
	printf ("coloured pixels: %d\n", colored);
	check ("chart drawn (chart.png)", ok && colored > 5000 &&
	       cairo_surface_write_to_png (surface, "chart.png") == CAIRO_STATUS_SUCCESS);
	cairo_surface_destroy (surface);

	surface = cairo_svg_surface_create ("chart.svg", w, h);
	ok = render (graph, surface, w, h);
	cairo_surface_finish (surface);
	check ("chart drawn (chart.svg)", ok && cairo_surface_status (surface) == CAIRO_STATUS_SUCCESS);
	cairo_surface_destroy (surface);
	g_object_unref (graph);

	/* formats (the 1900 date system of Excel: 45000 is 2023-03-15) */
	check_format ("#,##0.00", 1234.5, "1,234.50");
	check_format ("0.000E+00", 123456., "1.235E+05");
	check_format ("0%", 0.256, "26%");
	check_format ("# ?/?", 2.5, "2 1/2");
	check_format ("yyyy-mm-dd", 45000., "2023-03-15");
	check_format ("hh:mm:ss", 0.75, "18:00:00");
	/* (the second section, that of the negative numbers, shows them
	 * without their sign) */
	check_format ("[Red]-0.0;0.0", -3.26, "3.3");

	/* subnormal numbers, in units of 2^-1074 (the exact quotients,
	 * rounded) */
	check_strtod ("4.9e-324", 1);
	check_strtod ("1e-319", 20240);
	check_strtod ("1e-309", G_GUINT64_CONSTANT (202402253307311));

	/* y = 2x + 1 */
	xss[0] = (double *) xs;
	r = go_linear_regression (xss, 1, ys, 5, TRUE, res, NULL);
	printf ("regression: %d, intercept %.12g, slope %.12g\n", (int) r, res[0], res[1]);
	check ("linear regression", r == GO_REG_ok &&
	       fabs (res[0] - 1.) < 1e-9 && fabs (res[1] - 2.) < 1e-9);

	/* NaN and infinity as GOffice gives them */
	check ("go_nan, go_pinf", isnan (go_nan) && isinf (go_pinf) && go_pinf > 0);

	go_plugins_shutdown ();
	libgoffice_shutdown ();
	printf (failed ? "FAILED\n" : "all passed\n");
	return failed;
}
