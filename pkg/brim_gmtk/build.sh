#!/bin/sh
# build.sh: build gmtk 1.0.9 (libgmlib, the common functions of
# gnome-mplayer: preferences, files, parsing, audio devices; libgmtk, its
# GTK 3 widgets: the media player around MPlayer, the media tracker, the
# audio meter) for brim_gmtk with gcc 4.7.4 (brim_gcc) and brim_gmake,
# against brim_gtk3 and brim_glib. Install it in stage/brim_gmtk and
# check it; the ABI test is built by MIPSpro 7.4.4m.
set -e
V=1.0.9
D=${BRIM:-$HOME/brimbelle}
# the compilers write their temporary files in TMPDIR: keep them out of
# /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_gmtk
S=$D/stage/brim_gmtk
B=/usr/brimbelle
W=$D/build/gmtk
# GNU sed (brim_sed) first: libtool truncates its commands with the IRIX
# sed
PATH=$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
# bash for configure, and through it for libtool and the Makefiles: the
# libtool script uses +=, which the ksh of IRIX (/bin/sh) has not
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
OVERLAY="brim_gtk3"
. $D/tools/overlay.sh

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/gmtk-$V.tar.gz | tar xf -
cd gmtk-$V
# the tarball holds a libgmlib.la of its author's build
rm -f src/libgmlib.la
if [ -f $K/gmtk-$V-irix.patch ]; then
	patch -p1 < $K/gmtk-$V-irix.patch > $W/patch.log 2>&1 || { cat $W/patch.log >&2; exit 1; }
fi

# intltool: gmtk uses it only to update its translation template (gmake
# update-po in po/), never to build, and the intltool scripts of the
# tarball are empty files; configure wants the three programs (0.35.0 or
# later) and the XML::Parser module of perl, which brim_perl has not.
# Stubs, for configure only: the scripts answer --version and fail on
# anything else; an empty XML::Parser answers the require of the check.
mkdir -p $W/stub/XML
for t in update merge extract; do
	cat > $W/stub/intltool-$t <<EOS
#!/bin/sh
# stub of brim_gmtk/build.sh: configure only asks for the version
if [ "\$1" = --version ]; then echo "intltool-$t (stub) 0.50.2"; exit 0; fi
echo "intltool-$t: a stub of brim_gmtk/build.sh" >&2; exit 1
EOS
	chmod 755 $W/stub/intltool-$t
done
echo 'package XML::Parser; 1;' > $W/stub/XML/Parser.pm

# gcc 4.7 is gnu89 by default: -std=gnu99 (with gnu89, the math.h of IRIX
#   hides round and NAN).
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library.
# -Werror=implicit-function-declaration: a function used without its
#   declaration (missing on IRIX) stops the build.
# LDFLAGS: the run path, for the tests of configure and for the
#   libraries.
# --enable-keystore: the preferences in a key file,
#   ~/.config/gnome-mplayer/gnome-mplayer.conf (GKeyFile). Arch takes
#   GSettings, saved by dconf, which brimbelle has not (nor D-Bus): GLib
#   would use its memory backend, and nothing would be kept.
# --without-alsa, --without-pulseaudio: neither is on IRIX; the volume
#   is that of MPlayer (-softvol).
CC="$B/gcc-4.7/bin/gcc -mabi=n32" \
CFLAGS="-mips4 -mtune=r12000 -O2 -std=gnu99 -D_SGI_MP_SOURCE -Werror=implicit-function-declaration" \
CPPFLAGS="-I$B/include" LDFLAGS="-L$OV/lib32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
PATH=$W/stub:$PATH PERL5LIB=$W/stub \
$CONFIG_SHELL ./configure --prefix=$B --libdir=$B/lib32 --disable-dependency-tracking \
	--disable-static --enable-gtk3 --enable-keystore --with-gio \
	--without-alsa --without-pulseaudio > $W/configure.log 2>&1 ||
	{ tail -30 $W/configure.log >&2; exit 1; }
egrep '^checking for (GTK|GIO|X11|ALSA|PULSE)\.\.\.|^configure: (Using|Compiling)' $W/configure.log || true
egrep 'define (HAVE_GSETTINGS|HAVE_GCONF|GIO_ENABLED|X11_ENABLED|ENABLE_NLS|HAVE_ASOUNDLIB|HAVE_PULSEAUDIO) ' config.h || true
echo "backend: `sed -n 's/^BACKEND = //p' Makefile`, translations: `sed -n 's/^itlocaledir = //p' po/Makefile`"
# -k: every error of the build at once
if gmake -k > $W/make.log 2>&1; then :; else
	egrep ': error:|Error [0-9]' $W/make.log | sort | uniq -c >&2
	tail -5 $W/make.log >&2
	exit 1
fi
echo "warnings: `egrep -c ': warning:' $W/make.log || true`"
egrep ': warning:' $W/make.log | sed 's/:[0-9]*:[0-9]*: warning:/: warning:/' | sort | uniq -c | sort -rn | cut -c1-200

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
cd $S$B
rm -f lib32/*.la
# INSTALL: the generic instructions of autoconf (with /usr/local)
rm -f share/doc/gmtk/INSTALL
# libtool installs them 0644; IRIX shared objects are usually 0755
chmod 755 lib32/lib*.so.*.*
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
# no path of /usr/local, Nekoware or the build in the files
for f in `find . -type f -print`; do
	g=$f
	case "`file $f`" in
	*ELF*) cp $f $W/strip.tmp; /usr/bin/strip -f $W/strip.tmp; g=$W/strip.tmp ;;
	esac
	if /usr/bin/strings -a $g | egrep "/usr/(local|nekoware)|$D/" > $W/paths.txt; then
		echo "build.sh: $f:" >&2; sort -u $W/paths.txt | sed 5q >&2; exit 1
	fi
done
sh $D/tools/symcheck.sh $S $OV/lib32 > $W/sym.list ||
	{ echo "build.sh: symbols that no library defines:" >&2; cat $W/sym.list >&2; exit 1; }
for p in gmlib gmtk; do
	echo "$p.pc: `egrep '^(backend|preference_backend|gtk3)=|^Requires' lib32/pkgconfig/$p.pc | tr '\n' ' '`"
done

# a program built by MIPSpro on the staged libraries built by gcc: the
# preferences written to their key file and read back, and with DISPLAY,
# the media player widget of gmtk in a window
cat > $W/abi.c <<'EOC'
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <gtk/gtk.h>
#include <gmlib.h>
#include <gmtk.h>

int
main (int argc, char **argv)
{
	GmPrefStore *s;
	gchar *v;
	gint n;
	gboolean b;
	int ok = 1;

	s = gm_pref_store_new ("gmtk-abi");
	gm_pref_store_set_string (s, "word", "\303\251t\303\251");
	gm_pref_store_set_int (s, "number", 42);
	gm_pref_store_set_boolean (s, "flag", TRUE);
	gm_pref_store_free (s);
	s = gm_pref_store_new ("gmtk-abi");
	v = gm_pref_store_get_string (s, "word");
	n = gm_pref_store_get_int (s, "number");
	b = gm_pref_store_get_boolean (s, "flag");
	printf ("preferences: word %s, number %d, flag %d\n", v ? v : "(none)", n, b);
	if (v == NULL || strcmp (v, "\303\251t\303\251") != 0 || n != 42 || !b)
		ok = 0;
	gm_pref_store_free (s);
	if (getenv ("DISPLAY") != NULL) {
		GtkWidget *w, *p;

		gtk_init (&argc, &argv);
		w = gtk_window_new (GTK_WINDOW_TOPLEVEL);
		gtk_window_set_default_size (GTK_WINDOW (w), 320, 240);
		p = gmtk_media_player_new ();
		gtk_container_add (GTK_CONTAINER (w), p);
		gtk_widget_show_all (w);
		while (gtk_events_pending ())
			gtk_main_iteration ();
		printf ("gmtk: %s, realized %d, %dx%d\n", G_OBJECT_TYPE_NAME (p),
			gtk_widget_get_realized (p), gtk_widget_get_allocated_width (p),
			gtk_widget_get_allocated_height (p));
		if (!GMTK_IS_MEDIA_PLAYER (p) || !gtk_widget_get_realized (p))
			ok = 0;
		gtk_widget_destroy (w);
	}
	printf ("gmtk %s: %s\n", "1.0.9", ok ? "ok" : "FAILED");
	return !ok;
}
EOC
# MIPSpro does not know the -pthread of gthread-2.0.pc (brim_glib)
PKG_CONFIG_PATH=$S$B/lib32/pkgconfig:$PKG_CONFIG_PATH
export PKG_CONFIG_PATH
c99 -n32 -mips4 -O2 -D_SGI_MP_SOURCE -I$S$B/include/gmtk \
	`pkg-config --cflags gtk+-3.0 | sed 's/-pthread//g'` -o $W/abi $W/abi.c \
	-L$S$B/lib32 -L$OV/lib32 -L$B/lib32 -lgmtk -lgmlib \
	`pkg-config --libs gtk+-3.0 | sed 's/-pthread//g'` -lpthread -Wl,-rpath,$B/lib32
rm -rf $W/home
mkdir -p $W/home
(cd $W && HOME=$W/home XDG_CONFIG_HOME=$W/home/.config _RLDN32_ROOT=$S:$D/build/overlay:/ ./abi) ||
	{ echo "build.sh: the ABI test failed" >&2; exit 1; }
sed -n '/word/p' $W/home/.config/gmtk-abi/gmtk-abi.conf

mkdir -p src/brim_gmtk
cp $D/dl/gmtk-$V.tar.gz src/brim_gmtk/
if [ -f $K/gmtk-$V-irix.patch ]; then cp $K/gmtk-$V-irix.patch src/brim_gmtk/; fi
find . \( -type f -o -type l \) -print | sort | egrep -v '/include/|/locale/'
echo "`find include -type f -print | wc -l` headers," \
	"`find share/locale -type f -print 2>/dev/null | wc -l` translations"
