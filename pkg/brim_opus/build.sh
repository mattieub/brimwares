#!/bin/sh
# build.sh: build Opus 1.6.1 for brim_opus with MIPSpro, brim_bash and
# brim_gmake, and install it in stage/brim_opus.
# CHECK=1 also runs the test suite (results in build/opus/check.log).
set -e
V=1.6.1
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_opus
S=$D/stage/brim_opus
B=/usr/brimbelle
W=$D/build/opus
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
F="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196"

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/opus-$V.tar.gz | tar xf -
cd opus-$V

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (any program may load it with libpthread).
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# -OPT:IEEE_NaN_inf=ON: comparisons with NaN and infinity as IEEE 754
#   says. MIPSpro does not by default (!(x < 1e9f) may become x >= 1e9f,
#   x != x false): the encoder let a NaN through its checks, and
#   test_opus_encode died of SIGBUS in transient_analysis(), on the table
#   lookup that the NaN indexed.
# The floating-point build (the default; the R1x000 have a fast FPU),
# without the deep-learning extensions (DRED, deep PLC, OSCE: off by
# default).
# --disable-stack-protector, --disable-doc: no gcc hardening option, no
#   doxygen.
CC="c99 -n32" CFLAGS="$F" \
bash ./configure --prefix=$B --libdir=$B/lib32 \
	--disable-dependency-tracking --enable-shared --enable-static \
	--disable-stack-protector --disable-doc
egrep '^(CFLAGS|LIBM|CC) =' Makefile
egrep '^#define (HAVE_LRINTF?|FIXED_POINT|FLOAT_APPROX|OPUS_HAVE_RTCD|ENABLE_|MIPSr1_ASM|USE_ALLOCA|VAR_ARRAYS|NONTHREADSAFE_PSEUDOSTACK)' config.h || true
# configure adds gcc options to CFLAGS (-fvisibility=hidden, -W, -Wall,
# -Wextra...), which MIPSpro takes with a warning only: give back ours.
gmake CFLAGS="$F" > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`"
egrep 'cc-[0-9]+ c99: WARNING' $W/make.log | sed 's/.*\(cc-[0-9]*\).*/\1/' | sort | uniq -c || true

if [ -n "$CHECK" ]; then
	if gmake check CFLAGS="$F" > $W/check.log 2>&1; then r=PASS; else r=FAIL; fi
	echo "$r: gmake check" | tee -a $W/check.log
	egrep '^# (TOTAL|PASS|SKIP|XFAIL|FAIL|XPASS|ERROR)|^(FAIL|ERROR|XPASS):' \
		$W/check.log || true
	# The test vectors of RFC 6716, as updated by RFC 8251: 12 streams
	# decoded mono and stereo by opus_demo, compared with the reference
	# output by opus_compare, as the README of opus says. They are not in
	# the source archive:
	# https://opus-codec.org/docs/opus_testvectors-rfc8251.tar.gz
	# (74624664 bytes, SHA-256 6b26a22f9ba87b2b836906a9bb7afec5f8e54d49
	# 553b1200382520ee6fedfa55), in dl/ when it is there.
	T=$D/dl/opus_testvectors-rfc8251.tar.gz
	if [ -f $T ]; then
		(cd $W && gzip -dc $T | tar xf -)
		if bash tests/run_vectors.sh . $W/opus_newvectors 48000 > $W/vectors.log 2>&1
		then r=PASS; else r=FAIL; fi
		echo "$r: test vectors at 48000 Hz: `egrep -c 'output matches reference' $W/vectors.log || true` of 24 match"
		rm -rf $W/opus_newvectors tmp.out
		if [ $r = FAIL ]; then tail -5 $W/vectors.log >&2; exit 1; fi
	else
		echo "no $T: test vectors not run"
	fi
fi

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

# the staged library, from a program built like a user's: one second of a
# stereo signal (440 Hz left, 1 kHz right) encoded at 128 kbit/s in 20 ms
# frames, decoded, and compared with the input delayed by the lookahead
# of the encoder
cat > $W/rt.c <<'EOC'
#include <math.h>
#include <stdio.h>
#include <opus.h>
#define R 48000
#define FR 960
static double sig (int c, long i)
{
	return i < 0 ? 0 : 0.5 * sin (2 * 3.14159265358979323846 * (c ? 1000.0 : 440.0) * i / R);
}
int main (void)
{
	int e, n, c;
	opus_int32 la;
	OpusEncoder *enc = opus_encoder_create (R, 2, OPUS_APPLICATION_AUDIO, &e);
	OpusDecoder *dec;
	float in[2 * FR], out[2 * FR];
	unsigned char pkt[4000];
	long pos, i, bytes = 0;
	double err = 0, pow = 0;
	if (enc == NULL)
		return fprintf (stderr, "opus_encoder_create: %s\n", opus_strerror (e)), 1;
	dec = opus_decoder_create (R, 2, &e);
	if (dec == NULL)
		return fprintf (stderr, "opus_decoder_create: %s\n", opus_strerror (e)), 1;
	opus_encoder_ctl (enc, OPUS_SET_BITRATE (128000));
	opus_encoder_ctl (enc, OPUS_GET_LOOKAHEAD (&la));
	for (pos = 0; pos < R; pos += FR) {
		for (i = 0; i < FR; i++)
			for (c = 0; c < 2; c++)
				in[2 * i + c] = (float) sig (c, pos + i);
		n = opus_encode_float (enc, in, FR, pkt, sizeof pkt);
		if (n < 0)
			return fprintf (stderr, "opus_encode_float: %s\n", opus_strerror (n)), 1;
		bytes += n;
		n = opus_decode_float (dec, pkt, n, out, FR, 0);
		if (n != FR)
			return fprintf (stderr, "opus_decode_float: %d\n", n), 1;
		/* past the first 100 ms: the encoder has settled */
		if (pos >= R / 10)
			for (i = 0; i < FR; i++)
				for (c = 0; c < 2; c++) {
					double d = out[2 * i + c] - sig (c, pos + i - la);
					err += d * d;
					pow += sig (c, pos + i - la) * sig (c, pos + i - la);
				}
	}
	printf ("%s: %ld bytes for 1 s, lookahead %ld, SNR %.1f dB\n",
		opus_get_version_string (), bytes, (long) la, 10 * log10 (pow / err));
	opus_encoder_destroy (enc);
	opus_decoder_destroy (dec);
	return 10 * log10 (pow / err) < 10;
}
EOC
c99 -n32 -mips4 -O2 -diag_error 1196 -I$S$B/include/opus -o $W/rt $W/rt.c \
	-L$S$B/lib32 -lopus -lm -rpath $B/lib32
(
# rld searches the RPATH (/usr/brimbelle/lib32) before
# LD_LIBRARYN32_PATH: the stage goes first in the root path of rld
# instead, or an installed library would be the one tested
_RLDN32_ROOT=$S:/
export _RLDN32_ROOT
if $W/rt > $W/rt.out 2>&1; then :; else
	echo "build.sh: round trip:" >&2; cat $W/rt.out >&2; exit 1
fi
cat $W/rt.out
)	# no "|| exit 1": it would turn off set -e in the subshell
for f in lib32/libopus.so.*.*; do
	echo "== $f"; elfdump -L $f | egrep 'SONAME|RPATH|NEEDED'
	if elfdump -L $f | egrep "RPATH.*($D|build/|stage/)" > /dev/null; then
		echo "build.sh: $f: RPATH into the build tree" >&2; exit 1
	fi
done
mkdir -p src/brim_opus
cp $D/dl/opus-$V.tar.gz src/brim_opus/
