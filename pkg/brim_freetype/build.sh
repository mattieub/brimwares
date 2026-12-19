#!/bin/sh
# build.sh: build FreeType 2.15.0 for brim_freetype with MIPSpro, brim_bash
# and brim_gmake, against brim_zlib, brim_bzip2 and brim_libpng, and
# install it in stage/brim_freetype.
set -e
V=2.15.0
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) write their temporary files in
# TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_freetype
S=$D/stage/brim_freetype
B=/usr/brimbelle
W=$D/build/freetype
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
# only the .pc files of brimbelle
PKG_CONFIG_PATH=$B/lib32/pkgconfig; PKG_CONFIG_LIBDIR=$B/lib32/pkgconfig
export PKG_CONFIG_PATH PKG_CONFIG_LIBDIR

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/freetype-$V.tar.xz | tar xf -
cd freetype-$V
if [ -f $K/freetype-$V-irix.patch ]; then
	GIT_CEILING_DIRECTORIES=$D/build git apply -p1 $K/freetype-$V-irix.patch
fi

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (any program may load it with libpthread).
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# -Wl,-rpath: libtool takes a bare -rpath for its own option and leaves
#   it out of the link of libfreetype.so (libz.so.1, libbz2.so.1.0 and
#   libpng16.so of brimbelle, not the older libz.so of IRIX).
# zlib, bzip2 and png: compressed fonts (.gz, .bz2) and the color glyphs
#   of emoji fonts (PNG). No HarfBuzz (it needs FreeType: a loop), no
#   Brotli (WOFF2 fonts), no librsvg (SVG glyphs).
# --enable-freetype-config: older configure scripts still ask it.
CC="c99 -n32" \
CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196" \
CPPFLAGS="-I$B/include" LDFLAGS="-L$B/lib32 -Wl,-rpath,$B/lib32" \
MAKE=gmake bash ./configure --prefix=$B --libdir=$B/lib32 \
	--enable-shared --enable-static --enable-freetype-config \
	--with-zlib=yes --with-bzip2=yes --with-png=yes \
	--with-harfbuzz=no --with-brotli=no --with-librsvg=no \
	> $W/configure.log 2>&1 || { tail -30 $W/configure.log >&2; exit 1; }
egrep '^  (external zlib|bzip2|libpng|harfbuzz|brotli|librsvg)' $W/configure.log || true
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || {
	tail -30 $W/install.log >&2; exit 1; }
cd $S$B
rm -f lib32/*.la
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in lib32/libfreetype.so.*.*; do
	echo "== $f"; elfdump -L $f | egrep 'SONAME|RPATH|NEEDED'
	if elfdump -L $f | egrep "RPATH.*$B/lib32" > /dev/null; then :; else
		echo "build.sh: $f: no RPATH $B/lib32" >&2; exit 1
	fi
done

# the staged library, from a program built like a user's: open fonts of
# each format, render the A at 24 pixels (a CID-keyed font: its most
# inked glyph), and draw the A of the first font; the PCF font of X also
# gzip- and bzip2-compressed (zlib, bzip2) beside the compress (LZW) file
# of IRIX. DejaVu Sans (TrueType, test only, not packaged):
# dl/dejavu-fonts-ttf-2.37.tar.bz2.
cat > $W/ft.c <<'EOC'
#include <stdio.h>
#include <ft2build.h>
#include FT_FREETYPE_H
#include FT_FONT_FORMATS_H
/* a CID-keyed font has no character map: its most inked glyph of the
   first 300 */
static FT_UInt inked (FT_Face face)
{
	FT_UInt g, best = 0;
	unsigned r, c, most = 0;
	for (g = 1; g < 300 && g < (FT_UInt) face->num_glyphs; g++) {
		FT_Bitmap *bm = &face->glyph->bitmap;
		unsigned ink = 0;
		if (FT_Load_Glyph (face, g, FT_LOAD_RENDER) != 0)
			continue;
		for (r = 0; r < bm->rows; r++)
			for (c = 0; c < bm->width; c++)
				ink += bm->buffer[(long) r * bm->pitch + c] > 127;
		if (ink > most)
			most = ink, best = g;
	}
	return best;
}
int main (int argc, char **argv)
{
	FT_Library lib;
	FT_Int ma, mi, pa;
	int i, bad = 0;
	if (FT_Init_FreeType (&lib) != 0)
		return fprintf (stderr, "FT_Init_FreeType failed\n"), 1;
	FT_Library_Version (lib, &ma, &mi, &pa);
	printf ("FreeType %d.%d.%d\n", ma, mi, pa);
	for (i = 1; i < argc; i++) {
		FT_Face face;
		FT_Error e;
		FT_Bitmap *bm;
		unsigned r, c, ink = 0;
		if ((e = FT_New_Face (lib, argv[i], 0, &face)) != 0) {
			printf ("%s: FT_New_Face error %d\n", argv[i], e);
			bad = 1;
			continue;
		}
		if (FT_IS_SCALABLE (face))
			e = FT_Set_Pixel_Sizes (face, 0, 24);
		else
			e = FT_Select_Size (face, 0);
		if (e == 0 && face->charmap == NULL)
			e = FT_Load_Glyph (face, inked (face), FT_LOAD_RENDER);
		else if (e == 0)
			e = FT_Load_Char (face, 'A', FT_LOAD_RENDER);
		if (e != 0) {
			printf ("%s: render error %d\n", argv[i], e);
			bad = 1;
			FT_Done_Face (face);
			continue;
		}
		bm = &face->glyph->bitmap;
		for (r = 0; r < bm->rows; r++)
			for (c = 0; c < bm->width; c++) {
				unsigned char *row = bm->buffer + (long) r * bm->pitch;
				int on = bm->pixel_mode == FT_PIXEL_MODE_MONO
				    ? (row[c >> 3] >> (7 - (c & 7))) & 1
				    : row[c] > 127;
				ink += on;
				if (i == 1)
					putchar (on ? '#' : '.');
				if (i == 1 && c + 1 == bm->width)
					putchar ('\n');
			}
		printf ("%s: %s, %s %s, %ld glyphs, %s %ux%u, %u pixels on\n",
			argv[i], FT_Get_Font_Format (face), face->family_name,
			face->style_name ? face->style_name : "", face->num_glyphs,
			face->charmap ? "A" : "glyph", bm->width, bm->rows, ink);
		if (ink == 0)
			bad = 1;
		FT_Done_Face (face);
	}
	FT_Done_FreeType (lib);
	return bad;
}
EOC
c99 -n32 -mips4 -O2 -diag_error 1196 -I$S$B/include/freetype2 -o $W/ft $W/ft.c \
	-L$S$B/lib32 -lfreetype -L$B/lib32 -rpath $B/lib32
F=$W/fonts
mkdir -p $F
bzip2 -dc $D/dl/dejavu-fonts-ttf-2.37.tar.bz2 | (cd $F && tar xf - dejavu-fonts-ttf-2.37/ttf/DejaVuSans.ttf)
X=/usr/lib/X11/fonts
zcat $X/misc/6x13.pcf.Z > $F/6x13.pcf
gzip -c $F/6x13.pcf > $F/6x13.pcf.gz
bzip2 -c $F/6x13.pcf > $F/6x13.pcf.bz2
CID=`ls $X/CID/Bitstream-Unicode/CIDFont/* | sed 1q`
(
LD_LIBRARYN32_PATH=$S$B/lib32
export LD_LIBRARYN32_PATH
if $W/ft $F/dejavu-fonts-ttf-2.37/ttf/DejaVuSans.ttf \
    $X/Type1/AvantGarde-Book.pfa $CID $X/misc/6x13.pcf.Z \
    $F/6x13.pcf.gz $F/6x13.pcf.bz2 > $W/ft.out 2>&1; then :; else
	echo "build.sh: fonts:" >&2; cat $W/ft.out >&2; exit 1
fi
)	# no "|| exit 1": it would turn off set -e in the subshell
cat $W/ft.out
mkdir -p src/brim_freetype
cp $D/dl/freetype-$V.tar.xz src/brim_freetype/
if [ -f $K/freetype-$V-irix.patch ]; then cp $K/freetype-$V-irix.patch src/brim_freetype/; fi
find . \( -type f -o -type l \) -print | sort
