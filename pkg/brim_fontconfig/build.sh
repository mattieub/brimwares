#!/bin/sh
# build.sh: build fontconfig 2.18.4 for brim_fontconfig with Meson
# (brim_meson), samu (brim_samurai) and gcc 4.7.4 (brim_gcc): Meson does
# not know MIPSpro. Against brim_freetype and brim_expat; gperf of
# brim_gperf; python3 of brim_python3 makes fccase.h, fclang.h and the
# alias headers, and the links of conf.d. Installs in stage/brim_fontconfig.
set -e
V=2.18.4
DJ=2.37
D=${BRIM:-$HOME/brimbelle}
# gcc (/var/tmp/cc*) and the tests write their temporary files in
# TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_fontconfig
S=$D/stage/brim_fontconfig
B=/usr/brimbelle
W=$D/build/fontconfig
PATH=$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
PKG_CONFIG_PATH=$B/lib32/pkgconfig
export PATH PKG_CONFIG_PATH

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/fontconfig-$V.tar.xz | tar xf -
cd fontconfig-$V
# meson.build: the libtool name of IRIX, libfontconfig.so.2; src/fccfg.c:
# /usr/brimbelle/share, not /usr/local/share, when XDG_DATA_DIRS is not
# set; test/test-issue107.c, test-mt-fccfg.c: setenv by putenv
patch -p1 -s < $K/fontconfig-$V-irix.patch
find . -name '*.orig' -print | xargs rm -f

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (any program may load it with libpthread).
# the fonts: $B/share/fonts, and the outline fonts of IRIX (Type1, CID);
#   not its bitmap fonts (the X server draws them; the programs of Xft
#   want outline fonts, and 650 .pcf.Z files are slow to scan), and no
#   70-*bitmaps*.conf (as 2.15.0 had none).
# -Dcache-build=disabled: no fc-cache in DESTDIR; the exitop of
#   brim_fontconfig.sw.eoe builds the cache of the system.
# -Doptimization=2: the release buildtype would be -O3.
# -Dc_std=gnu11: the project asks for c11; with -std=c11 gcc does not
#   define _SGI_SOURCE, and the headers of IRIX hide what is beside POSIX.
# -L$B/lib32: ld32 looks for the libraries that the shared libraries of
#   the link need (libexpat.so.2 of libfontconfig) in the -L directories;
#   when one is not there, it warns (WARNING 129) and adds /usr/lib32 to
#   the run path of the output (fc-cache had /usr/brimbelle/lib32:/usr/lib32).
CC=gcc \
CFLAGS="-mabi=n32 -mips4 -mtune=r12000 -D_SGI_MP_SOURCE" \
LDFLAGS="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
meson setup --prefix=$B --libdir=lib32 --sysconfdir=etc --localstatedir=var \
	--mandir=share/man -Dc_std=gnu11 -Doptimization=2 -Ddebug=false -Db_colorout=never \
	-Ddefault_library=both -Ddoc=disabled -Dnls=disabled \
	-Dcache-build=disabled -Dtests=enabled -Dtests-external-fonts=disabled \
	-Dtests-bwrap=disabled -Dxml-backend=expat -Dbitmap-conf=noinstall \
	-Ddefault-fonts-dirs=$B/share/fonts \
	-Dadditional-fonts-dirs=/usr/lib/X11/fonts/Type1,/usr/lib/X11/fonts/CID \
	_build > $W/setup.log 2>&1 || { tail -30 $W/setup.log >&2; exit 1; }
egrep "atomics|Program (gperf|python3|pytest)|Run-time dependency|linker for|font dir|Checking for function" $W/setup.log || true
# the atomic operations of fontconfig (reference counts, the global
# configuration): the __sync builtins of gcc (gcc 4.7 has no stdatomic.h);
# without them it would use plain operations
grep HAVE_INTEL_ATOMIC_PRIMITIVES _build/meson-config.h ||
	{ echo "build.sh: no atomic operations" >&2; exit 1; }
meson compile -C _build > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `grep -c 'warning:' $W/make.log`"
meson test -C _build --num-processes 1 > $W/check.log 2>&1 ||
	{ tail -40 $W/check.log >&2; echo "build.sh: meson test failed" >&2; exit 1; }
egrep "^ *[0-9]+/[0-9]+ |^(Ok|Expected Fail|Fail|Unexpected Pass|Skipped|Timeout):" $W/check.log || true

rm -rf $S
meson install -C _build --destdir $S > $W/install.log 2>&1 ||
	{ tail -30 $W/install.log >&2; exit 1; }
# the man pages: meson makes them only with docbook2man, which IRIX has
# not; the archive has them made
mkdir -p $S$B/share/man/man1 $S$B/share/man/man3 $S$B/share/man/man5
cp doc/*.3 $S$B/share/man/man3/
cp doc/fonts-conf.5 $S$B/share/man/man5/
for p in `cd $S$B/bin && ls`; do cp $p/$p.1 $S$B/share/man/man1/; done
cd $S$B
rm -rf share/doc share/locale share/gettext
file bin/* lib32/libfontconfig.so.*
ls -l etc/fonts/conf.d | sed -n 2,4p
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in lib32/libfontconfig.so.*.* bin/*; do
	r=`elfdump -L $f | egrep RPATH || true`
	case "$r" in
	*build*) echo "build.sh: $f: $r" >&2; exit 1 ;;
	esac
done
for f in lib32/libfontconfig.so.*.* bin/fc-cache; do
	echo "== $f"; elfdump -L $f | egrep 'SONAME|RPATH|NEEDED'
done

# the staged programs, with the outline fonts of IRIX, DejaVu (test only)
# and the conf.d of the package: time of a first fc-cache, then matches.
# _RLDN32_LIST: the staged library, not the installed one (the run path
# of the programs goes before LD_LIBRARYN32_PATH)
mkdir -p $W/fonts $W/cache
bzip2 -dc $D/dl/dejavu-fonts-ttf-$DJ.tar.bz2 | (cd $W/fonts && tar xf - \
	dejavu-fonts-ttf-$DJ/ttf/DejaVuSans.ttf \
	dejavu-fonts-ttf-$DJ/ttf/DejaVuSansMono.ttf \
	dejavu-fonts-ttf-$DJ/ttf/DejaVuSerif.ttf)
cat > $W/fonts.conf <<EOC
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig>
	<dir>/usr/lib/X11/fonts/Type1</dir>
	<dir>/usr/lib/X11/fonts/CID</dir>
	<dir>$W/fonts</dir>
	<cachedir>$W/cache</cachedir>
	<include ignore_missing="yes">$S$B/etc/fonts/conf.d</include>
</fontconfig>
EOC
(
FONTCONFIG_FILE=$W/fonts.conf
_RLDN32_LIST=`ls $S$B/lib32/libfontconfig.so.*.*`:DEFAULT
export FONTCONFIG_FILE _RLDN32_LIST
cd $S$B/bin
echo "== fc-cache -V: `./fc-cache -V 2>&1`"
echo "== fc-cache (empty cache)"; /usr/bin/time ./fc-cache
echo "== fc-cache (valid cache)"; /usr/bin/time ./fc-cache
echo "== fc-list: `./fc-list | wc -l` fonts, `./fc-list :lang=fr family | wc -l` for French"
for p in monospace sans-serif serif Courier Helvetica Times 'Utopia:bold' \
	'Swiss721' 'DejaVu Sans Mono:bold'; do
	printf '%-24s ' "$p"; ./fc-match "$p"
done
echo "== fc-list (valid cache)"; /usr/bin/time ./fc-list > /dev/null
)
# the ABI between MIPSpro and gcc: libXft, tk and xterm, built with
# MIPSpro, call this library built with gcc; FcValue (16 bytes, a union
# with a double) goes by value both ways
cat > $W/abi.c <<'EOC'
#include <stdio.h>
#include <string.h>
#include <fontconfig/fontconfig.h>
int
main (void)
{
	FcPattern *p = FcPatternCreate ();
	FcValue v, s, d, r;
	FcChar8 *n;
	double x = 0;
	int bad = 0;

	v.type = FcTypeString;
	v.u.s = (const FcChar8 *) "DejaVu Sans";
	d.type = FcTypeDouble;
	d.u.d = 12.5;
	if (!FcPatternAdd (p, FC_FAMILY, v, FcTrue) || !FcPatternAdd (p, FC_SIZE, d, FcTrue))
		bad |= 1;
	s = FcValueSave (v);
	if (s.type != FcTypeString || strcmp ((const char *) s.u.s, "DejaVu Sans") != 0)
		bad |= 2;
	if (!FcValueEqual (v, s) || FcValueEqual (v, d))
		bad |= 4;
	if (FcPatternGet (p, FC_FAMILY, 0, &r) != FcResultMatch || !FcValueEqual (r, v))
		bad |= 8;
	if (FcPatternGetDouble (p, FC_SIZE, 0, &x) != FcResultMatch || x != 12.5)
		bad |= 16;
	n = FcNameUnparse (p);
	if (n == NULL || strstr ((const char *) n, "12.5") == NULL)
		bad |= 32;
	printf ("abi: %s, %s\n", n ? (const char *) n : "(null)", bad ? "FAILED" : "ok");
	FcValueDestroy (s);
	FcStrFree (n);
	FcPatternDestroy (p);
	return bad;
}
EOC
/usr/bin/c99 -n32 -mips4 -O2 -diag_error 1035,1196 -I$S$B/include -o $W/abi $W/abi.c \
	-L$S$B/lib32 -L$B/lib32 -lfontconfig
_RLDN32_LIST=`ls $S$B/lib32/libfontconfig.so.*.*`:DEFAULT $W/abi ||
	{ echo "build.sh: the ABI test failed" >&2; exit 1; }

mkdir -p src/brim_fontconfig
cp $D/dl/fontconfig-$V.tar.xz $K/fontconfig-$V-irix.patch src/brim_fontconfig/
find . \( -type f -o -type l \) -print | sort | egrep -v '/man3/'
echo "`ls share/man/man3 | wc -l` pages in share/man/man3"
