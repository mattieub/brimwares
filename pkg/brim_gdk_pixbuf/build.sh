#!/bin/sh
# build.sh: build gdk-pixbuf 2.44.8 for brim_gdk_pixbuf with Meson
# (brim_meson), samu (brim_samurai) and gcc 4.7.4 (brim_gcc): Meson does
# not know MIPSpro. Install it in stage/brim_gdk_pixbuf, check it, then
# run its tests.
set -e
V=2.44.8
D=${BRIM:-$HOME/brimbelle}
# the compilers and the tests write their temporary files in TMPDIR:
# keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_gdk_pixbuf
S=$D/stage/brim_gdk_pixbuf
B=/usr/brimbelle
W=$D/build/gdk-pixbuf
PATH=$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
# shared-mime-info from its stage while brim_shared_mime_info is not
# installed
OVERLAY="brim_shared_mime_info"
. $D/tools/overlay.sh

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/gdk-pixbuf-$V.tar.xz | tar xf -
cd gdk-pixbuf-$V

# the MIME database for the build (the images of the tests are made
# into resources by the gdk-pixbuf just built), the tests and the
# checks: gdk-pixbuf knows the format of an image by its MIME type
# (gio_sniffing), which GIO finds in the database of shared-mime-info.
# Built from the XML of shared-mime-info (staged or installed) into
# $W/mime
M=$OV/share/mime/packages
[ -d $M ] || M=$B/share/mime/packages
rm -rf $W/mime
mkdir -p $W/mime/mime/packages
cp $M/*.xml $W/mime/mime/packages/
update-mime-database $W/mime/mime > /dev/null
XDG_DATA_DIRS=$W/mime
export XDG_DATA_DIRS

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (gdk-pixbuf is threaded).
# -Doptimization=2: the release buildtype would be -O3.
# The loaders: PNG (brim_libpng), JPEG (brim_libjpeg) and GIF, built
#   into the library (-Dbuiltin_loaders=all): no module to load and no
#   loaders.cache to keep up to date for them. TIFF is not in brimbelle;
#   glycin (the Rust loaders of GNOME) neither; the "others" (BMP, ICO,
#   XPM...) stay off, as upstream.
# -Dgio_sniffing=true: the type of an image is that of the MIME
#   database of shared-mime-info (brim_shared_mime_info), through GIO.
# -Dman=false: the man pages need rst2man (docutils), not in brimbelle.
# -Dg_macro__has_attribute_flag_enum=0: gmacros.h of GLib 2.90 tests
#   g_macro__has_attribute(flag_enum), which has no fallback for the
#   compilers without __has_attribute (gcc 4.7): an error with the
#   -Werror=undef of gdk-pixbuf. 0 is what #if makes of it anyway.
F="-mabi=n32 -mips4 -mtune=r12000 -D_SGI_MP_SOURCE -Dg_macro__has_attribute_flag_enum=0 -I$B/include"
CC=gcc CFLAGS="$F" LDFLAGS="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
meson setup --prefix=$B --libdir=lib32 --wrap-mode=nodownload \
	-Doptimization=2 -Ddebug=false -Db_colorout=never -Ddefault_library=both \
	-Dpng=enabled -Djpeg=enabled -Dgif=enabled -Dtiff=disabled \
	-Dglycin=disabled -Dandroid=disabled -Dothers=disabled \
	-Dbuiltin_loaders=all -Dgio_sniffing=true -Dintrospection=disabled \
	-Dman=false -Dgtk_doc=false -Ddocumentation=false -Dthumbnailer=disabled \
	-Dtests=true -Dinstalled_tests=false -Drelocatable=false \
	_build > $W/setup.log 2>&1 || { tail -30 $W/setup.log >&2; exit 1; }
egrep "Run-time dependency|Program (rst2man|xmllint|glib-compile-resources)|Builtin|loaders" $W/setup.log || true
meson compile -C _build > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `grep -c 'warning:' $W/make.log || true`"

rm -rf $S
meson install -C _build --destdir $S > $W/install.log 2>&1 ||
	{ tail -30 $W/install.log >&2; exit 1; }
# (the cache of the loader modules, lib32/gdk-pixbuf-2.0/2.10.0/
# loaders.cache, is written at the installation by
# gdk-pixbuf-query-loaders --update-cache: an exit operation of inst)
cd $S$B
file lib32/libgdk_pixbuf-2.0.so.*.* bin/*
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in lib32/libgdk_pixbuf-2.0.so.*.* bin/*; do
	case "`file $f`" in *ELF*) ;; *) continue ;; esac
	echo "$f:" `elfdump -L $f | egrep 'SONAME|NEEDED|RPATH' | awk '{print $3}'`
	case "`elfdump -L $f | egrep RPATH || true`" in
	*build*|*stage*|*overlay*) echo "build.sh: $f: bad run path" >&2; exit 1 ;;
	esac
done
for f in `find . -type f -print`; do
	# (/usr/bin/strings, that of IRIX: the strings of the data of a
	# binary. meson install shortens the run path of the build in place
	# in .dynstr, where the rest of it stays, referenced by no entry;
	# the run path itself is checked above. ld32 records its command
	# line, -L paths included, in each binary: not a dependency, mkdist
	# skips it too)
	if /usr/bin/strings $f | egrep -v "^ld32::" | egrep "/usr/(local|nekoware)|$D/" > $W/paths.txt; then
		echo "build.sh: $f:" >&2; sort -u $W/paths.txt | sed 5q >&2; exit 1
	fi
done
sed -n '/^Requires/p;/^Libs/p;/^Cflags/p;/^gdk_pixbuf_/p' lib32/pkgconfig/gdk-pixbuf-2.0.pc

# the staged programs and a program built by MIPSpro on the staged
# library built by gcc: load the PNG, JPEG and GIF of the tests, scale,
# composite, save as PNG and JPEG, and the format of a file guessed
# through the MIME database
cat > $W/abi.c <<'EOC'
#include <stdio.h>
#include <string.h>
#include <gdk-pixbuf/gdk-pixbuf.h>

int
main (int argc, char **argv)
{
	GError *e = NULL;
	GdkPixbuf *p, *s;
	GdkPixbufFormat *f;
	int i, w, h, bad = 0;

	for (i = 1; i < argc; i++) {
		p = gdk_pixbuf_new_from_file (argv[i], &e);
		if (p == NULL) {
			printf ("%s: %s\n", argv[i], e->message);
			bad |= 1;
			g_clear_error (&e);
			continue;
		}
		f = gdk_pixbuf_get_file_info (argv[i], &w, &h);
		printf ("%s: %dx%d, %d channels, %s\n", strrchr (argv[i], '/') + 1,
			gdk_pixbuf_get_width (p), gdk_pixbuf_get_height (p),
			gdk_pixbuf_get_n_channels (p),
			f ? gdk_pixbuf_format_get_name (f) : "?");
		s = gdk_pixbuf_scale_simple (p, 32, 24, GDK_INTERP_BILINEAR);
		gdk_pixbuf_composite (s, s, 0, 0, 16, 12, 0.5, 0.25, 0.5, 0.5,
			GDK_INTERP_HYPER, 128);
		if (gdk_pixbuf_get_width (s) != 32 ||
		    !gdk_pixbuf_save (s, "abi-out.png", "png", &e, "compression", "9", NULL) ||
		    !gdk_pixbuf_save (s, "abi-out.jpg", "jpeg", &e, "quality", "80", NULL))
			bad |= 2;
		g_object_unref (s);
		g_object_unref (p);
	}
	p = gdk_pixbuf_new_from_file ("abi-out.jpg", &e);
	if (p == NULL || gdk_pixbuf_get_height (p) != 24)
		bad |= 4;
	printf ("gdk-pixbuf %s: %s\n", GDK_PIXBUF_VERSION, bad ? "FAILED" : "ok");
	return bad;
}
EOC
c99 -n32 -mips4 -O2 -I$S$B/include/gdk-pixbuf-2.0 `pkg-config --cflags glib-2.0` \
	-o $W/abi $W/abi.c -L$S$B/lib32 -L$B/lib32 -lgdk_pixbuf-2.0 -lgobject-2.0 \
	-lgio-2.0 -lglib-2.0 -rpath $B/lib32
T=$W/gdk-pixbuf-$V/tests
(cd $W && _RLDN32_ROOT=$S:/ ./abi $T/test-image.png $T/icc-profile.jpeg $T/test-animation.gif) ||
	{ echo "build.sh: the ABI test failed" >&2; exit 1; }
_RLDN32_ROOT=$S:/ ./bin/gdk-pixbuf-query-loaders | egrep -v '^#|^$' | sed 5q || true
_RLDN32_ROOT=$S:/ ./bin/gdk-pixbuf-pixdata $T/test-image.png $W/t.pixdata
ls -l $W/t.pixdata | awk '{print "pixdata:", $5, "bytes"}'

# the tests, one at a time, with 10 times the timeouts of the project
cd $W/gdk-pixbuf-$V
meson test -C _build --num-processes 1 --timeout-multiplier 10 > $W/check.log 2>&1 || true
cp _build/meson-logs/testlog.txt $W/testlog.txt
egrep "^ *[0-9]+/[0-9]+ |^(Ok|Expected Fail|Fail|Unexpected Pass|Skipped|Timeout):" $W/check.log || true
bad=`egrep "^ *[0-9]+/[0-9]+ .* (FAIL|TIMEOUT|ERROR)" $W/check.log || true`
if [ -n "$bad" ]; then echo "build.sh: tests failed:" >&2; echo "$bad" >&2; exit 1; fi

cd $S$B
mkdir -p src/brim_gdk_pixbuf
cp $D/dl/gdk-pixbuf-$V.tar.xz src/brim_gdk_pixbuf/
find . \( -type f -o -type l \) -print | sort | egrep -v '/include/|/locale/'
echo "`find include -type f -print | wc -l` headers"
