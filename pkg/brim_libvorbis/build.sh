#!/bin/sh
# build.sh: build libvorbis 1.3.7 for brim_libvorbis with MIPSpro, brim_bash
# and brim_gmake, against brim_libogg, and install it in
# stage/brim_libvorbis.
# CHECK=1 also runs the test suite (results in build/libvorbis/check.log).
set -e
V=1.3.7
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libvorbis
S=$D/stage/brim_libvorbis
B=/usr/brimbelle
W=$D/build/libvorbis
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
F="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196"
# brim_libogg from its stage when it is not installed yet
OVERLAY=brim_libogg
. $D/tools/overlay.sh

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/libvorbis-$V.tar.xz | tar xf -
cd libvorbis-$V

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (any program may load it with libpthread).
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# -OPT:IEEE_NaN_inf=ON: comparisons with NaN and infinity as IEEE 754
#   says. MIPSpro does not by default (!(x < 1e9f) may become x >= 1e9f):
#   a decoder of any file has to see its NaN (the encoder of brim_opus
#   let one through without it, and died of SIGBUS).
# configure puts its own flags for the IRIX cc before these: -O2 -w
#   -signed.
# -Wl,-rpath: libtool takes a bare -rpath for its own option; the
#   libraries need the RPATH /usr/brimbelle/lib32 for libogg.so.1.
CC="c99 -n32" CFLAGS="$F" \
LDFLAGS="-Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 \
	--disable-dependency-tracking --enable-shared --enable-static
egrep '^(CFLAGS|OGG_CFLAGS|OGG_LIBS) =' Makefile
gmake

if [ -n "$CHECK" ]; then
	if gmake check > $W/check.log 2>&1; then r=PASS; else r=FAIL; fi
	echo "$r: gmake check" | tee -a $W/check.log
	egrep '^# (TOTAL|PASS|SKIP|XFAIL|FAIL|XPASS|ERROR)|^(FAIL|ERROR|XPASS):|rror|ailed' \
		$W/check.log || true
fi

rm -rf $S
gmake install DESTDIR=$S
cd $S$B
rm -f lib32/*.la
rm -rf share/doc
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi

# the staged libraries, from a program built like a user's: one second
# of a stereo sine (440 Hz left, 1 kHz right) encoded by libvorbisenc
# (VBR, quality 0.4) into a file, decoded by libvorbisfile, and compared
cat > $W/rt.c <<'EOC'
#include <math.h>
#include <stdio.h>
#include <string.h>
#include <vorbis/vorbisenc.h>
#include <vorbis/vorbisfile.h>
#define N 44100
static double sig (int c, long i)
{
	return 0.5 * sin (2 * 3.14159265358979323846 * (c ? 1000.0 : 440.0) * i / 44100);
}
static ogg_stream_state os;
static FILE *out;
static long bytes;
static void pages (int flush)
{
	ogg_page og;
	while (flush ? ogg_stream_flush (&os, &og) : ogg_stream_pageout (&os, &og)) {
		fwrite (og.header, 1, og.header_len, out);
		fwrite (og.body, 1, og.body_len, out);
		bytes += og.header_len + og.body_len;
	}
}
int main (int argc, char **argv)
{
	vorbis_info vi;
	vorbis_comment vc;
	vorbis_dsp_state vd;
	vorbis_block vb;
	ogg_packet op, h1, h2, h3;
	OggVorbis_File vf;
	long i, pos, got = 0;
	double err = 0, pow = 0;
	int c, bs;
	if (argc != 2 || (out = fopen (argv[1], "wb")) == NULL)
		return 1;
	vorbis_info_init (&vi);
	if (vorbis_encode_init_vbr (&vi, 2, 44100, 0.4f) != 0)
		return fprintf (stderr, "vorbis_encode_init_vbr failed\n"), 1;
	vorbis_comment_init (&vc);
	vorbis_comment_add_tag (&vc, "TITLE", "sine");
	vorbis_analysis_init (&vd, &vi);
	vorbis_block_init (&vd, &vb);
	ogg_stream_init (&os, 1);
	vorbis_analysis_headerout (&vd, &vc, &h1, &h2, &h3);
	ogg_stream_packetin (&os, &h1);
	ogg_stream_packetin (&os, &h2);
	ogg_stream_packetin (&os, &h3);
	pages (1);
	/* blocks of 1024 samples, then the end: vorbis_analysis_wrote (0) */
	for (pos = 0;; pos += 1024) {
		long n = N - pos < 1024 ? N - pos : 1024;
		if (n < 0)
			n = 0;
		if (n > 0) {
			float **b = vorbis_analysis_buffer (&vd, n);
			for (i = 0; i < n; i++)
				for (c = 0; c < 2; c++)
					b[c][i] = (float) sig (c, pos + i);
		}
		vorbis_analysis_wrote (&vd, n);	/* 0: the end */
		while (vorbis_analysis_blockout (&vd, &vb) == 1) {
			vorbis_analysis (&vb, NULL);
			vorbis_bitrate_addblock (&vb);
			while (vorbis_bitrate_flushpacket (&vd, &op)) {
				ogg_stream_packetin (&os, &op);
				pages (0);
			}
		}
		if (n == 0)
			break;
	}
	pages (1);
	fclose (out);
	if (ov_fopen (argv[1], &vf) != 0)
		return fprintf (stderr, "ov_fopen failed\n"), 1;
	if (ov_info (&vf, -1)->channels != 2 || ov_info (&vf, -1)->rate != 44100
	    || ov_pcm_total (&vf, -1) != N)
		return fprintf (stderr, "wrong stream: %ld samples\n",
			(long) ov_pcm_total (&vf, -1)), 1;
	if (strcmp (ov_comment (&vf, -1)->user_comments[0], "TITLE=sine") != 0)
		return fprintf (stderr, "wrong comment\n"), 1;
	for (;;) {
		float **pcm;
		long n = ov_read_float (&vf, &pcm, 4096, &bs);
		if (n < 0)
			return fprintf (stderr, "ov_read_float: %ld\n", n), 1;
		if (n == 0)
			break;
		for (i = 0; i < n; i++)
			for (c = 0; c < 2; c++) {
				double d = pcm[c][i] - sig (c, got + i);
				err += d * d;
				pow += sig (c, got + i) * sig (c, got + i);
			}
		got += n;
	}
	ov_clear (&vf);
	if (got != N)
		return fprintf (stderr, "%ld samples decoded\n", got), 1;
	printf ("libvorbis %s: %ld bytes, %ld samples, SNR %.1f dB\n",
		vorbis_version_string (), bytes, got,
		10 * log10 (pow / err));
	return 10 * log10 (pow / err) < 20;
}
EOC
c99 -n32 -mips4 -O2 -diag_error 1196 -I$S$B/include -I$OV/include -I$B/include \
	-o $W/rt $W/rt.c -L$S$B/lib32 -lvorbisenc -lvorbisfile -lvorbis \
	-L$OV/lib32 -L$B/lib32 -logg -lm -rpath $B/lib32
(
# rld searches the RPATH (/usr/brimbelle/lib32) before
# LD_LIBRARYN32_PATH: the stage and the overlay go first in the root path
# of rld instead, or an installed library would be the one tested
_RLDN32_ROOT=$S:$D/build/overlay:/
export _RLDN32_ROOT
if $W/rt $W/sine.ogg > $W/rt.out 2>&1; then :; else
	echo "build.sh: round trip:" >&2; cat $W/rt.out >&2; exit 1
fi
cat $W/rt.out
)	# no "|| exit 1": it would turn off set -e in the subshell
for f in lib32/libvorbis*.so.*.*; do
	echo "== $f"; elfdump -L $f | egrep 'SONAME|RPATH|NEEDED'
	if elfdump -L $f | egrep "RPATH.*($D|build/|stage/)" > /dev/null; then
		echo "build.sh: $f: RPATH into the build tree" >&2; exit 1
	fi
	if elfdump -L $f | egrep "RPATH.*$B/lib32" > /dev/null; then :; else
		echo "build.sh: $f: no RPATH $B/lib32 (libogg.so.1)" >&2; exit 1
	fi
done
if egrep "$OV" lib32/pkgconfig/*.pc; then
	echo "build.sh: overlay path in the pkg-config files" >&2; exit 1
fi
mkdir -p src/brim_libvorbis
cp $D/dl/libvorbis-$V.tar.xz src/brim_libvorbis/
