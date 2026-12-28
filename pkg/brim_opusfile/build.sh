#!/bin/sh
# build.sh: build opusfile 0.12 for brim_opusfile with MIPSpro, brim_bash
# and brim_gmake, against brim_libogg and brim_opus, and install it in
# stage/brim_opusfile. (opusfile has no test suite: see the checks below.)
set -e
V=0.12
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_opusfile
S=$D/stage/brim_opusfile
B=/usr/brimbelle
W=$D/build/opusfile
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
F="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196"
# brim_libogg and brim_opus from their stage when not installed yet
OVERLAY="brim_libogg brim_opus"
. $D/tools/overlay.sh

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/opusfile-$V.tar.gz | tar xf -
cd opusfile-$V

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (any program may load it with libpthread).
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# -OPT:IEEE_NaN_inf=ON: comparisons with NaN and infinity as IEEE 754
#   says. MIPSpro does not by default (!(x < 1e9f) may become x >= 1e9f):
#   a decoder of any file has to see its NaN (the encoder of brim_opus
#   let one through without it, and died of SIGBUS).
# -Wl,-rpath: libtool takes a bare -rpath for its own option; the
#   libraries need the RPATH /usr/brimbelle/lib32 for libogg and libopus.
# --disable-http: no streams over HTTP(S) (they would need OpenSSL; the
#   players of brimbelle read the network themselves).
# --disable-doc: no doxygen. The examples are built (not installed), for
#   the checks below.
CC="c99 -n32" CFLAGS="$F" \
LDFLAGS="-L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 \
	--disable-dependency-tracking --enable-shared --enable-static \
	--disable-http --disable-doc
egrep '^(CFLAGS|DEPS_CFLAGS|DEPS_LIBS|CC) =' Makefile
# configure adds gcc options to CFLAGS, which MIPSpro would take with a
# warning only: give back ours
gmake CFLAGS="$F" > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`"
egrep 'cc-[0-9]+ c99: WARNING' $W/make.log | sed 's/.*\(cc-[0-9]*\).*/\1/' | sort | uniq -c || true

rm -rf $S
gmake install DESTDIR=$S
cd $S$B
rm -f lib32/*.la
rm -rf share/doc
chmod 755 lib32/lib*.so.*
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi

# the staged library, from a program built like a user's: 3 s of a
# stereo signal (440 Hz left, 1 kHz right) encoded by libopus at
# 128 kbit/s into an Ogg Opus file (OpusHead, OpusTags), read back by
# opusfile (length, tags, samples, a seek); then the seeking example of
# opusfile seeks it at random and checks every position
cat > $W/rt.c <<'EOC'
#include <math.h>
#include <stdio.h>
#include <string.h>
#include <ogg/ogg.h>
#include <opus.h>
#include <opusfile.h>
#define R 48000
#define N (3 * R)
#define FR 960
static double sig (int c, long i)
{
	return i < 0 ? 0 : 0.5 * sin (2 * 3.14159265358979323846 * (c ? 1000.0 : 440.0) * i / R);
}
static ogg_stream_state os;
static FILE *out;
static void pages (int flush)
{
	ogg_page og;
	while (flush ? ogg_stream_flush (&os, &og) : ogg_stream_pageout (&os, &og)) {
		fwrite (og.header, 1, og.header_len, out);
		fwrite (og.body, 1, og.body_len, out);
	}
}
static void le16 (unsigned char *p, int v) { p[0] = v & 255; p[1] = v >> 8; }
static void le32 (unsigned char *p, long v) { le16 (p, v & 0xffff); le16 (p + 2, v >> 16); }
int main (int argc, char **argv)
{
	unsigned char head[19], tags[64], pkt[4000];
	ogg_packet op;
	opus_int32 la;
	int e, c, n, li, k, off = 0;
	long pos, i, got = 0, got2;
	static float all[2 * N], aft[2 * (R / 2 + FR + 5760)];
	float in[2 * FR];
	double err = 0, pow = 0;
	OggOpusFile *of;
	const OpusTags *t;
	OpusEncoder *enc = opus_encoder_create (R, 2, OPUS_APPLICATION_AUDIO, &e);
	if (argc != 2 || enc == NULL || (out = fopen (argv[1], "wb")) == NULL)
		return 1;
	opus_encoder_ctl (enc, OPUS_SET_BITRATE (128000));
	opus_encoder_ctl (enc, OPUS_GET_LOOKAHEAD (&la));
	ogg_stream_init (&os, 7);
	memcpy (head, "OpusHead", 8);
	head[8] = 1; head[9] = 2; le16 (head + 10, la); le32 (head + 12, R);
	le16 (head + 16, 0); head[18] = 0;
	op.packet = head; op.bytes = 19; op.b_o_s = 1; op.e_o_s = 0;
	op.granulepos = 0; op.packetno = 0;
	ogg_stream_packetin (&os, &op);
	pages (1);
	memcpy (tags, "OpusTags", 8); le32 (tags + 8, 2); memcpy (tags + 12, "rt", 2);
	le32 (tags + 14, 1); le32 (tags + 18, 10); memcpy (tags + 22, "TITLE=sine", 10);
	op.packet = tags; op.bytes = 32; op.b_o_s = 0; op.packetno = 1;
	ogg_stream_packetin (&os, &op);
	pages (1);
	/* N samples, and enough frames for the lookahead too */
	for (pos = 0; pos < N + la; pos += FR) {
		for (i = 0; i < FR; i++)
			for (c = 0; c < 2; c++)
				in[2 * i + c] = pos + i < N ? (float) sig (c, pos + i) : 0;
		n = opus_encode_float (enc, in, FR, pkt, sizeof pkt);
		if (n < 0)
			return fprintf (stderr, "opus_encode_float: %s\n", opus_strerror (n)), 1;
		op.packet = pkt; op.bytes = n; op.packetno++;
		op.e_o_s = pos + FR >= N + la;
		/* the granule position counts the pre-skip; the last page ends
		   the stream at N samples */
		op.granulepos = op.e_o_s ? N + la : pos + FR;
		ogg_stream_packetin (&os, &op);
		pages (0);
	}
	pages (1);
	fclose (out);
	opus_encoder_destroy (enc);

	if ((of = op_open_file (argv[1], &e)) == NULL)
		return fprintf (stderr, "op_open_file: %d\n", e), 1;
	if (op_channel_count (of, -1) != 2 || op_pcm_total (of, -1) != N)
		return fprintf (stderr, "wrong stream: %ld samples\n", (long) op_pcm_total (of, -1)), 1;
	t = op_tags (of, -1);
	if (t == NULL || opus_tags_query (t, "TITLE", 0) == NULL
	    || strcmp (opus_tags_query (t, "TITLE", 0), "sine") != 0)
		return fprintf (stderr, "wrong tags\n"), 1;
	while ((n = op_read_float_stereo (of, all + 2 * got, 2 * (N - got) < 2 * 5760 ? 2 * (N - got) : 2 * 5760)) > 0) {
		if (got >= R / 10)
			for (i = 0; i < n; i++)
				for (c = 0; c < 2; c++) {
					double d = all[2 * (got + i) + c] - sig (c, got + i);
					err += d * d;
					pow += sig (c, got + i) * sig (c, got + i);
				}
		got += n;
		if (got == N)
			break;
	}
	if (n < 0 || got != N)
		return fprintf (stderr, "op_read: %d, %ld samples\n", n, got), 1;
	/* The seeks, against the samples of the decoding from the start
	   (all): to 50 ms, opusfile decodes again from the start of the
	   stream, and the samples have to be the same. To 2 s, it decodes
	   from 80 ms before: the decoder is not yet in the state of a
	   decoding from the start (CELT predicts the energy of each band from
	   the frame before; on this sine, a new decoder started 80 ms before
	   a frame gives it up to 0.15 off, 160 ms 0.02, 500 ms nothing). The
	   samples from 500 ms after the target have to be the same. */
	for (k = 0; k < 2; k++) {
		long to = k ? 2 * R : R / 20, skip = k ? R / 2 : 0;
		if (op_pcm_seek (of, to) != 0 || op_pcm_tell (of) != to)
			return fprintf (stderr, "op_pcm_seek (%ld) failed\n", to), 1;
		for (got2 = 0; got2 < skip + FR; got2 += n)
			if ((n = op_read_float_stereo (of, aft + 2 * got2, 2 * 5760)) <= 0)
				return fprintf (stderr, "op_read after the seek to %ld: %d\n", to, n), 1;
		for (i = 0, li = 0; i < FR; i++)
			for (c = 0; c < 2; c++)
				if (fabs (aft[2 * (skip + i) + c] - all[2 * (to + skip + i) + c]) > 1e-4)
					li++;
		printf ("opusfile: seek to %ld, then %ld samples: %d of %d samples off\n",
			to, skip, li, 2 * FR);
		off += li;
	}
	op_free (of);
	printf ("opusfile: %ld samples, SNR %.1f dB\n", got, 10 * log10 (pow / err));
	return 10 * log10 (pow / err) < 10 || off > 0;
}
EOC
c99 -n32 -mips4 -O2 -diag_error 1196 -I$S$B/include/opus -I$OV/include -I$OV/include/opus \
	-I$B/include -I$B/include/opus -o $W/rt $W/rt.c \
	-L$S$B/lib32 -lopusfile -L$OV/lib32 -L$B/lib32 -lopus -logg -lm -rpath $B/lib32
(
# rld searches the RPATH (/usr/brimbelle/lib32) before
# LD_LIBRARYN32_PATH: the stage and the overlay go first in the root path
# of rld instead, or an installed library would be the one tested
_RLDN32_ROOT=$S:$D/build/overlay:/
export _RLDN32_ROOT
if $W/rt $W/sine.opus > $W/rt.out 2>&1; then :; else
	echo "build.sh: round trip:" >&2; cat $W/rt.out >&2; exit 1
fi
cat $W/rt.out
# the example programs are libtool wrappers: their real program, in
# .libs, finds the staged library through the root path of rld
x=$W/opusfile-$V/examples/.libs/seeking_example
[ -x $x ] || x=$W/opusfile-$V/examples/seeking_example
if $x $W/sine.opus > $W/seek.out 2>&1; then :; else
	echo "build.sh: seeking_example:" >&2; tail -20 $W/seek.out >&2; exit 1
fi
tail -3 $W/seek.out
)	# no "|| exit 1": it would turn off set -e in the subshell
for f in lib32/libopusfile.so.*.* lib32/libopusurl.so.*.*; do
	[ -f $f ] || continue
	echo "== $f"; elfdump -L $f | egrep 'SONAME|RPATH|NEEDED'
	if elfdump -L $f | egrep "RPATH.*($D|build/|stage/)" > /dev/null; then
		echo "build.sh: $f: RPATH into the build tree" >&2; exit 1
	fi
	if elfdump -L $f | egrep "RPATH.*$B/lib32" > /dev/null; then :; else
		echo "build.sh: $f: no RPATH $B/lib32" >&2; exit 1
	fi
done
if egrep "$OV" lib32/pkgconfig/*.pc; then
	echo "build.sh: overlay path in the pkg-config files" >&2; exit 1
fi
mkdir -p src/brim_opusfile
cp $D/dl/opusfile-$V.tar.gz src/brim_opusfile/
