#!/bin/sh
# build.sh: install adwaita-icon-theme 3.38.0 (the icon theme of GNOME 3
# and the default icon theme of GTK 3) for brim_adwaita_icon_theme, in
# stage/brim_adwaita_icon_theme. Nothing is compiled. Check that the
# staged GTK of brim_gtk3 finds its icons, and that
# gtk-update-icon-cache takes the theme.
set -e
V=3.38.0
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_adwaita_icon_theme
S=$D/stage/brim_adwaita_icon_theme
B=/usr/brimbelle
W=$D/build/adwaita
PATH=$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
OVERLAY="brim_gtk3 brim_hicolor_icon_theme"
. $D/tools/overlay.sh

rm -rf $W $S
mkdir -p $W
cd $W
xz -dc $D/dl/adwaita-icon-theme-$V.tar.xz | tar xf -
cd adwaita-icon-theme-$V
# The archive has the icons in colour as PNG (8x8 to 512x512) and the
# symbolic icons as SVG only; configure would make PNG copies of these
# (*.symbolic.png) with gtk-encode-symbolic-svg, which needs an SVG
# loader in gdk-pixbuf (librsvg). None are made (the cache variable: a
# GTK_ENCODE_SYMBOLIC_SVG=false would be looked up in PATH, where
# brim_gtk3 has the program): with
# brim_librsvg, GTK draws the SVG themselves.
# Under bash: the /bin/sh of IRIX is a ksh.
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
$CONFIG_SHELL ./configure --prefix=$B ac_cv_path_GTK_ENCODE_SYMBOLIC_SVG=false > $W/configure.log 2>&1 ||
	{ tail -30 $W/configure.log >&2; exit 1; }
egrep "checking for (gtk-|git|icontool|inkscape)" $W/configure.log
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -30 $W/install.log >&2; exit 1; }
cd $S$B
echo "`find share/icons/Adwaita -name '*.png' -print | wc -l` PNG," \
	"`find share/icons/Adwaita -name '*.symbolic.png' -print | wc -l` symbolic PNG," \
	"`find share/icons/Adwaita -name '*.svg' -print | wc -l` SVG," \
	"`find share/icons/Adwaita/cursors -type f -print | wc -l` X cursors"
find . -type f -print | egrep -v '^\./share/icons/Adwaita/' | sort

# the cache that the exit operation writes, made here by the staged
# gtk-update-icon-cache of brim_gtk3 (the overlay is first in PATH) (then removed: it is not packaged)
_RLDN32_ROOT=$D/build/overlay:/ gtk-update-icon-cache -f -q $S$B/share/icons/Adwaita
ls -l $S$B/share/icons/Adwaita/icon-theme.cache | awk '{print "icon-theme.cache:", $5, "bytes"}'
rm -f $S$B/share/icons/Adwaita/icon-theme.cache

# a program built by MIPSpro on the staged GTK: icons of the theme
# looked up as GTK does it (Adwaita, then hicolor), and loaded
cat > $W/icons.c <<'EOC'
#include <stdio.h>
#include <gtk/gtk.h>

int
main (int argc, char **argv)
{
	static const char *names[] = { "go-previous", "folder", "user-home",
		"image-missing", "document-save", "dialog-warning",
		"edit-find-symbolic", NULL };
	static const int sizes[] = { 16, 24, 48 };
	GtkIconTheme *t;
	GdkPixbuf *p;
	GError *e;
	int i, j, bad = 0;

	t = gtk_icon_theme_new ();
	gtk_icon_theme_set_search_path (t, (const char **) argv + 1, argc - 1);
	gtk_icon_theme_set_custom_theme (t, "Adwaita");
	for (i = 0; names[i]; i++)
		for (j = 0; j < 3; j++) {
			e = NULL;
			p = gtk_icon_theme_load_icon (t, names[i], sizes[j], 0, &e);
			if (p) {
				printf ("%s %d: %dx%d\n", names[i], sizes[j],
					gdk_pixbuf_get_width (p), gdk_pixbuf_get_height (p));
				if (gdk_pixbuf_get_width (p) != sizes[j])
					bad = 1;
				g_object_unref (p);
			} else {
				printf ("%s %d: %s\n", names[i], sizes[j], e->message);
				/* the symbolic icons are SVG only */
				if (!g_str_has_suffix (names[i], "-symbolic"))
					bad = 1;
				g_error_free (e);
			}
		}
	printf ("icons: %s\n", bad ? "FAILED" : "ok");
	return bad;
}
EOC
c99 -n32 -mips4 -O2 `pkg-config --cflags gtk+-3.0 | sed 's/-pthread//g'` \
	-o $W/icons $W/icons.c -L$OV/lib32 -L$B/lib32 -lgtk-3 -lgdk_pixbuf-2.0 \
	-lgobject-2.0 -lglib-2.0 -rpath $B/lib32
_RLDN32_ROOT=$D/build/overlay:/ $W/icons $S$B/share/icons $OV/share/icons $B/share/icons ||
	{ echo "build.sh: the icon test failed" >&2; exit 1; }

mkdir -p src/brim_adwaita_icon_theme
cp $D/dl/adwaita-icon-theme-$V.tar.xz src/brim_adwaita_icon_theme/
