#!/bin/sh
# build.sh: build GTK 3.24.52 (the X11 backend) for brim_gtk3 with Meson
# (brim_meson), samu (brim_samurai) and gcc 4.7.4 (brim_gcc): Meson does
# not know MIPSpro. Install it in stage/brim_gtk3 and check it; the ABI
# test draws a label in an offscreen window when DISPLAY is set.
set -e
V=3.24.52
D=${BRIM:-$HOME/brimbelle}
# the compilers and the tests write their temporary files in TMPDIR:
# keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_gtk3
S=$D/stage/brim_gtk3
B=/usr/brimbelle
W=$D/build/gtk
PATH=$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
# "build.sh again": build again in the tree of the last run, after a
# change of the IRIX patch, rather than from the start (3 hours): see
# below; the rest (install, checks, tests) is the same. OLDTIMES=1:
# the same, though packages of the overlay were staged again since
# (see below).
A=
[ "$1" = again ] && A=1
# the packages of the chain that may be built but not installed yet
OVERLAY="brim_pixman brim_cairo brim_fribidi brim_harfbuzz brim_pango brim_atk brim_libepoxy brim_shared_mime_info brim_gdk_pixbuf"
if [ -n "$A" ]; then
	# the build tree depends on the files of the overlay of its first run
	# (all these packages were staged, not installed, for 3.24.52-1):
	# the same overlay again, from stages that have not changed since
	if [ ! -f $W/setup.log ] || [ ! -d $W/gtk-$V/_build ]; then
		echo "build.sh: again: no build tree" >&2; exit 1
	fi
	# OLDTIMES=1: a package staged again since, and installed now (the
	# same libraries by name), keeps in the overlay the time of the first
	# run, so that ninja does not compile all GTK again against its new
	# headers; what is linked again is linked against it, as installed
	for p in $OVERLAY; do
		if find $D/stage/$p -newer $W/setup.log -print | grep . > /dev/null; then
			if [ -z "$OLDTIMES" ]; then
				echo "build.sh: again: stage/$p changed since the first run" >&2; exit 1
			fi
			echo "build.sh: again: stage/$p changed since the first run (OLDTIMES)"
		fi
	done
	OVERLAY_FORCE=1
fi
. $D/tools/overlay.sh
if [ -n "$A" ] && [ -n "$OLDTIMES" ]; then
	find $OVROOT -newer $W/setup.log -print | xargs touch -r $W/setup.log
fi

if [ -n "$A" ]; then
	# the sources unpacked and patched again aside: only the files that
	# differ replace those of the build tree, so that ninja builds again
	# only what depends on them
	rm -rf $W/fresh
	mkdir $W/fresh
	cd $W/fresh
	xz -dc $D/dl/gtk-$V.tar.xz | tar xf -
	cd gtk-$V
	patch -p1 -s < $K/gtk-$V-irix.patch
	if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi
	for f in `find . -type f -print`; do
		if cmp -s $f $W/gtk-$V/$f; then :; else
			echo "build.sh: again: $f"
			mkdir -p `dirname $W/gtk-$V/$f`
			cp $f $W/gtk-$V/$f
		fi
	done
	cd $W/gtk-$V
	rm -rf $W/fresh
else
rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/gtk-$V.tar.xz | tar xf -
cd gtk-$V
# The IRIX patch: meson.build makes xrandr (the X server and the X
# libraries of IRIX have no RandR) and atk-bridge (AT-SPI, over D-Bus)
# optional, as GTK 3 has the code without them (HAVE_RANDR, and
# HAVE_ATK_BRIDGE in gtk/a11y/gtkaccessibility.c); gtk/gtkdnd.c uses the
# XInput 2 events in root_key_filter() without #ifdef XINPUT_2 (IRIX has
# XInput 1 only); gtk/gtkprintoperation-portal.c: O_CLOEXEC is 0, as GTK
# does in filetransferportal.c (IRIX has no O_CLOEXEC); gdk/x11/meson.build
# builds the XInput 2 devices only with XInput 2, as the autotools build
# did, and gdk/x11/gdkdisplay-x11.c calls XIGetClientPointer() only with
# it (without it there is one seat); gtk/gtkstylecontext.c does not call
# bsearch() on the empty style property cache (the bsearch() of IRIX
# reads base + size * ((nmemb - 1) / 2) for nmemb 0 when base is NULL,
# a crash in every program at its first widget style property);
# gdk/x11/gdkdnd-x11.c includes
# <X11/keysym.h>, which the
# <X11/Xutil.h> of IRIX does not; testsuite/gtk/objects-finalize.c
# names the XInput 2 device manager by name (g_type_from_name);
# gdk/x11/gdkcursor-x11.c packs the bits of a cursor made from an image
# (CAIRO_FORMAT_A1) in the byte order of the machine (they were packed
# as on a little-endian one: scrambled cursors on IRIX).
patch -p1 -s < $K/gtk-$V-irix.patch
if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library.
# -Dc_std=gnu99: GTK 3 sets no C standard, and gcc 4.7 defaults to
#   gnu89; in C99 mode gcc defines __c99, for which the math.h of IRIX
#   declares round(), nearbyint(), isnan(), NAN...
# -Doptimization=2: the release buildtype would be -O3.
# -Dg_macro__has_attribute_flag_enum=0: the gmacros.h of brim_glib
#   2.90.3 tests it in #if with no fallback for compilers without
#   __has_attribute (gcc 4.7).
# The X11 backend only; no colord, CUPS, cloudproviders, tracker,
#   sysprof; the print backends file and lpr. The man pages need
#   xsltproc and the DocBook stylesheets: not built.
F="-mabi=n32 -mips4 -mtune=r12000 -D_SGI_MP_SOURCE -Dg_macro__has_attribute_flag_enum=0"
CC=gcc CFLAGS="$F" LDFLAGS="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
meson setup --prefix=$B --libdir=lib32 --wrap-mode=nodownload \
	-Doptimization=2 -Ddebug=false -Db_colorout=never -Ddefault_library=both \
	-Dc_std=gnu99 -Dx11_backend=true -Dwayland_backend=false -Dbroadway_backend=false \
	-Dwin32_backend=false -Dquartz_backend=false -Dxinerama=no \
	-Dcloudproviders=false -Dprofiler=false -Dtracker3=false \
	-Dprint_backends=file,lpr -Dcolord=no -Dgtk_doc=false -Dman=false \
	-Dintrospection=false -Ddemos=true -Dexamples=false -Dtests=true \
	-Dinstalled_tests=false \
	_build > $W/setup.log 2>&1 || { tail -30 $W/setup.log >&2; exit 1; }
egrep "Run-time dependency|Has header|Checking for function|Checking if .* has member|Checking whether type" $W/setup.log | egrep -v "YES" || true
sed -n '/^ *Display backends/,/^ *Examples/p' $W/setup.log
fi
# -k 0: every file that fails is listed at once
ninja -C _build -k 0 > $W/make.log 2>&1 ||
	{ egrep "error:" $W/make.log | sort | uniq -c >&2; exit 1; }
echo "warnings: `grep -c 'warning:' $W/make.log || true`"

rm -rf $S
meson install -C _build --destdir $S > $W/install.log 2>&1 ||
	{ tail -30 $W/install.log >&2; exit 1; }
cd $S$B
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
for f in `find . -type f -print`; do
	# (/usr/bin/strings, that of IRIX: the strings of the data of a
	# binary; meson install shortens the run path in place in .dynstr,
	# the rest of it stays, referenced by no entry; ld32 records its
	# command line in each binary)
	if /usr/bin/strings $f | egrep -v "^ld32::" | egrep "/usr/(local|nekoware)|$D/" > $W/paths.txt; then
		echo "build.sh: $f:" >&2; sort -u $W/paths.txt | sed 5q >&2; exit 1
	fi
done
# a function called without its declaration still links into a shared
# library; rld refuses it only when a program starts
sh $D/tools/symcheck.sh $S $OV/lib32 > $W/sym.list ||
	{ echo "build.sh: symbols that no library defines:" >&2; cat $W/sym.list >&2; exit 1; }
for f in lib32/pkgconfig/*.pc; do echo "$f: `sed -n 's/^Requires: //p' $f`"; done

# a program built by MIPSpro on the staged libraries built by gcc: the
# version, then (with DISPLAY) a label in an offscreen window (never
# shown), drawn into a pixbuf: its size and its dark pixels
cat > $W/abi.c <<'EOC'
#include <stdio.h>
#include <gtk/gtk.h>

int
main (int argc, char **argv)
{
	GtkWidget *w, *l;
	GdkPixbuf *p;
	const guchar *px;
	int x, y, n, stride, dark = 0, pw, ph;

	if (gtk_check_version (3, 24, 0) != NULL) {
		printf ("gtk %d.%d.%d: FAILED (version)\n", gtk_get_major_version (),
			gtk_get_minor_version (), gtk_get_micro_version ());
		return 1;
	}
	if (getenv ("DISPLAY") == NULL) {
		printf ("gtk %d.%d.%d: no DISPLAY, version ok\n", gtk_get_major_version (),
			gtk_get_minor_version (), gtk_get_micro_version ());
		return 0;
	}
	if (!gtk_init_check (&argc, &argv)) {
		printf ("gtk: FAILED (gtk_init_check)\n");
		return 1;
	}
	w = gtk_offscreen_window_new ();
	l = gtk_label_new ("Hello, IRIX 6.5");
	gtk_container_add (GTK_CONTAINER (w), l);
	gtk_widget_show_all (w);
	for (n = 0; n < 200 && gtk_events_pending (); n++)
		gtk_main_iteration ();
	while (gtk_events_pending ())
		gtk_main_iteration ();
	p = gtk_offscreen_window_get_pixbuf (GTK_OFFSCREEN_WINDOW (w));
	if (p == NULL) {
		printf ("gtk: FAILED (no pixbuf)\n");
		return 1;
	}
	pw = gdk_pixbuf_get_width (p);
	ph = gdk_pixbuf_get_height (p);
	n = gdk_pixbuf_get_n_channels (p);
	stride = gdk_pixbuf_get_rowstride (p);
	px = gdk_pixbuf_read_pixels (p);
	for (y = 0; y < ph; y++)
		for (x = 0; x < pw; x++)
			if (px[y * stride + n * x + 1] < 96)
				dark++;
	gdk_pixbuf_save (p, "abi.png", "png", NULL, NULL);
	printf ("gtk %d.%d.%d: label %dx%d, %d dark pixels, display %s: %s\n",
		gtk_get_major_version (), gtk_get_minor_version (),
		gtk_get_micro_version (), pw, ph, dark,
		gdk_display_get_name (gdk_display_get_default ()),
		(pw > 50 && ph > 10 && dark > 30) ? "ok" : "FAILED");
	return !(pw > 50 && ph > 10 && dark > 30);
}
EOC
# (without -pthread, which gmodule-2.0 and gthread-2.0 of glib give, and
# which c99 does not know: libpthread comes with -lgtk-3)
c99 -n32 -mips4 -O2 -I$S$B/include/gtk-3.0 `pkg-config --cflags pango cairo gdk-pixbuf-2.0 atk gobject-2.0 harfbuzz | sed 's/-pthread//g'` \
	-o $W/abi $W/abi.c -L$S$B/lib32 -L$OV/lib32 -L$B/lib32 -lgtk-3 -lgdk-3 \
	-lgdk_pixbuf-2.0 -lgobject-2.0 -lglib-2.0 -rpath $B/lib32
(cd $W && _RLDN32_ROOT=$S:$D/build/overlay:/ ./abi) ||
	{ echo "build.sh: the ABI test failed" >&2; exit 1; }

# what the exit operations run: gtk-query-immodules-3.0 loads every
# input method module, glib-compile-schemas takes the schemas (--strict)
n=`_RLDN32_ROOT=$S:$D/build/overlay:/ $S$B/bin/gtk-query-immodules-3.0 $S$B/lib32/gtk-3.0/3.0.0/immodules/*.so | grep -c '^"/' || true`
echo "gtk-query-immodules-3.0: $n modules"
[ "$n" -eq `ls $S$B/lib32/gtk-3.0/3.0.0/immodules/*.so | wc -l` ] ||
	{ echo "build.sh: an input method module does not load" >&2; exit 1; }
glib-compile-schemas --strict --dry-run $S$B/share/glib-2.0/schemas ||
	{ echo "build.sh: the schemas do not compile" >&2; exit 1; }

# the tests of GTK (meson test), one at a time, with 10 times the
# timeouts of the project; they need the X server (DISPLAY), and some
# show a window for a moment
if [ -n "$DISPLAY" ]; then
	cd $W/gtk-$V
	meson test -C _build --num-processes 1 --timeout-multiplier 10 > $W/check.log 2>&1 || true
	sed -n '/^Ok:/,/^Timeout:/p' $W/check.log
	egrep '^ *[0-9]+/[0-9]+ .* (FAIL|TIMEOUT|ERROR|SKIP|UNEXPECTEDPASS) ' $W/check.log || true
fi

cd $S$B
mkdir -p src/brim_gtk3
cp $D/dl/gtk-$V.tar.xz $K/gtk-$V-irix.patch src/brim_gtk3/
find . \( -type f -o -type l \) -print | sort | egrep -v '/include/|/locale/|/icons/' | sed 80q
echo "`find include -type f -print | wc -l` headers, `find share/locale -type f -print | wc -l` translations"
