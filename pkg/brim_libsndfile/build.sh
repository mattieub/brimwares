#!/bin/sh
# build.sh: build libsndfile 1.2.2 for brim_libsndfile with MIPSpro,
# brim_bash and brim_gmake, against brim_libogg, brim_libvorbis, brim_flac
# and brim_opus, and install it in stage/brim_libsndfile.
# CHECK=1 also runs the test suite (results in build/libsndfile/check.log).
set -e
V=1.2.2
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libsndfile
S=$D/stage/brim_libsndfile
B=/usr/brimbelle
W=$D/build/libsndfile
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
F="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196"
# the codecs from their stage when they are not installed yet
OVERLAY="brim_libogg brim_libvorbis brim_flac brim_opus"
. $D/tools/overlay.sh

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/libsndfile-$V.tar.xz | tar xf -
cd libsndfile-$V
# IRIX 6.5 has no strnlen (see the patch)
/usr/sbin/patch -p1 -s < $K/libsndfile-$V-irix.patch
find . -name "*.orig" -print | xargs rm -f

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (any program may load it with libpthread).
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# -OPT:IEEE_NaN_inf=ON: comparisons with NaN and infinity as IEEE 754
#   says. MIPSpro does not by default (!(x < 1e9f) may become x >= 1e9f):
#   a decoder of any file has to see its NaN (the encoder of brim_opus
#   let one through without it, and died of SIGBUS).
# -L/-Wl,-rpath: libtool takes a bare -rpath for its own option; the
#   library needs the RPATH /usr/brimbelle/lib32 for the codecs.
# FLAC, Ogg Vorbis and Ogg Opus through brim_flac, brim_libvorbis and
# brim_opus. --disable-mpeg: MP3 needs LAME (to write) as well as mpg123,
# and brimbelle has no LAME. --disable-sqlite: only for sndfile-regtest.
# --disable-alsa: Linux only.
CC="c99 -n32" CFLAGS="$F" CXX=CC \
LDFLAGS="-L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 \
	--disable-dependency-tracking --enable-shared --enable-static \
	--disable-mpeg --disable-sqlite --disable-alsa
egrep '^(CFLAGS|EXTERNAL_XIPH_LIBS|CC) =' Makefile
egrep '^#define (HAVE_EXTERNAL_XIPH_LIBS|ENABLE_EXPERIMENTAL_CODE|CPU_IS_BIG_ENDIAN|CPU_IS_LITTLE_ENDIAN|CPU_CLIPS_|HAVE_LRINTF?|HAVE_MPEG|SIZEOF_OFF_T|HAVE_SSIZE_T)' src/config.h || true
egrep '^#define HAVE_EXTERNAL_XIPH_LIBS 1' src/config.h > /dev/null ||
	{ echo "build.sh: no FLAC, Vorbis, Opus" >&2; exit 1; }
egrep '^#define CPU_IS_BIG_ENDIAN 1' src/config.h > /dev/null ||
	{ echo "build.sh: not big-endian" >&2; exit 1; }
# configure adds gcc options to CFLAGS (-Wall, -Wpointer-arith...), which
# MIPSpro takes with a warning (and -Wall with hundreds of remarks): give
# back ours
gmake CFLAGS="$F" > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`"
egrep 'cc-[0-9]+ c99: WARNING' $W/make.log | sed 's/.*\(cc-[0-9]*\).*/\1/' | sort | uniq -c || true

if [ -n "$CHECK" ]; then
	# an encoder change in libopus 1.6 makes the Opus lossy comparison at
	# 12 kHz fail by a small margin, on every system (libsndfile issue
	# 1107, same failing sample as on Linux): skip that one test
	perl -pi -e 's|^\./tests/lossy_comp_test ogg_opus$|echo "    lossy_comp_test ogg_opus: skipped, fails with libopus 1.6 (libsndfile issue 1107)"|' tests/test_wrapper.sh
	egrep '^echo .*lossy_comp_test ogg_opus: skipped' tests/test_wrapper.sh > /dev/null ||
		{ echo "build.sh: Opus lossy test not found" >&2; exit 1; }
	if gmake check CFLAGS="$F" > $W/check.log 2>&1; then r=PASS; else r=FAIL; fi
	echo "$r: gmake check" | tee -a $W/check.log
	egrep '^# (TOTAL|PASS|SKIP|XFAIL|FAIL|XPASS|ERROR)|^(FAIL|ERROR|XPASS):' \
		$W/check.log || true
	egrep -i 'fail|error' $W/check.log | sort | uniq -c | sort -rn | sed 20q || true
fi

rm -rf $S
gmake install DESTDIR=$S
cd $S$B
# libtool cannot relink programs against libraries in DESTDIR on IRIX
# (inherit_rpath): it installed its wrapper scripts. Each wrapper holds
# the relink command, with /usr/brimbelle/lib32 as the only run path; run
# it against the staged libraries (as brim_gettext does).
for f in bin/*; do
	grep "temporary wrapper script for" $f > /dev/null || continue
	relink_command=
	eval "`sed -n '/^relink_command=/p' $f`"
	if [ -z "$relink_command" ]; then echo "build.sh: $f: no relink command" >&2; exit 1; fi
	relink_command=`echo "$relink_command" | sed "s|@OUTPUT@|$S$B/$f.new|; s| -L$B/lib32 | -L$S$B/lib32 -L$B/lib32 |"`
	eval "$relink_command"
	mv $f.new $f
	chmod 755 $f
	echo "build.sh: $f linked again"
done
rm -f lib32/*.la
rm -rf share/doc
# sndfile-play has no audio output for IRIX (it prints "Playing sound not
# supported on this platform"): not installed
rm -f bin/sndfile-play share/man/man1/sndfile-play.1
chmod 755 lib32/lib*.so.*
for f in bin/*; do
	if sed 1q $f | egrep '^#!' > /dev/null; then :; else /usr/bin/strip $f; fi
done
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi

# the staged library, from a program built like a user's: 2 s of a
# stereo signal written as WAV, AIFF and FLAC (16 bits: read back
# identical), and as Ogg Vorbis and Ogg Opus (read back with a good SNR);
# then sndfile-info on each file
cat > $W/rt.c <<'EOC'
#include <math.h>
#include <stdio.h>
#include <string.h>
#include <sndfile.h>
#define R 48000
#define N (2 * R)
static short in[2 * N], out[2 * N];
static int one (const char *name, int format, int exact)
{
	SF_INFO si;
	SNDFILE *f;
	sf_count_t n;
	long i, k = 0;
	double err = 0, pow = 0, best = 0;
	memset (&si, 0, sizeof si);
	si.samplerate = R; si.channels = 2; si.format = format;
	if (! sf_format_check (&si))
		return fprintf (stderr, "%s: format not supported\n", name), 1;
	if ((f = sf_open (name, SFM_WRITE, &si)) == NULL)
		return fprintf (stderr, "%s: %s\n", name, sf_strerror (NULL)), 1;
	sf_set_string (f, SF_STR_TITLE, "sine");
	if (sf_writef_short (f, in, N) != N)
		return fprintf (stderr, "%s: %s\n", name, sf_strerror (f)), 1;
	sf_close (f);
	memset (&si, 0, sizeof si);
	if ((f = sf_open (name, SFM_READ, &si)) == NULL)
		return fprintf (stderr, "%s: %s\n", name, sf_strerror (NULL)), 1;
	n = sf_readf_short (f, out, N);
	sf_close (f);
	if (si.channels != 2 || si.samplerate != R || n < N - 2000)
		return fprintf (stderr, "%s: %ld frames read\n", name, (long) n), 1;
	if (exact) {
		if (n != N || memcmp (in, out, sizeof in) != 0)
			return fprintf (stderr, "%s: samples differ\n", name), 1;
		printf ("%s: %ld frames, identical\n", name, (long) n);
		return 0;
	}
	/* lossy: the best alignment within 2000 samples (the decoder may
	   keep or drop a delay) */
	for (k = -2000; k <= 2000; k += 1) {
		err = pow = 0;
		for (i = R / 4; i < n - 2000 && i < N - 2000; i += 7) {
			double a = in[2 * (i + (k < 0 ? 0 : k))], b = out[2 * (i + (k < 0 ? -k : 0))];
			err += (a - b) * (a - b); pow += a * a;
		}
		if (err > 0 && 10 * log10 (pow / err) > best)
			best = 10 * log10 (pow / err);
		else if (err == 0) { best = 99; break; }
	}
	printf ("%s: %ld frames, SNR %.1f dB\n", name, (long) n, best);
	return best < 10;
}
int main (void)
{
	long i;
	int r = 0;
	for (i = 0; i < N; i++) {
		in[2 * i] = (short) (16000 * sin (2 * 3.14159265358979323846 * 440 * i / R));
		in[2 * i + 1] = (short) (16000 * sin (2 * 3.14159265358979323846 * 1000 * i / R));
	}
	printf ("%s\n", sf_version_string ());
	r |= one ("t.wav", SF_FORMAT_WAV | SF_FORMAT_PCM_16, 1);
	r |= one ("t.aiff", SF_FORMAT_AIFF | SF_FORMAT_PCM_16, 1);
	r |= one ("t.flac", SF_FORMAT_FLAC | SF_FORMAT_PCM_16, 1);
	r |= one ("t.ogg", SF_FORMAT_OGG | SF_FORMAT_VORBIS, 0);
	r |= one ("t.opus", SF_FORMAT_OGG | SF_FORMAT_OPUS, 0);
	return r;
}
EOC
c99 -n32 -mips4 -O2 -diag_error 1196 -I$S$B/include -o $W/rt $W/rt.c \
	-L$S$B/lib32 -lsndfile -lm -rpath $B/lib32
(
# rld searches the RPATH (/usr/brimbelle/lib32) before
# LD_LIBRARYN32_PATH: the stage and the overlay go first in the root path
# of rld instead, or an installed library would be the one tested
_RLDN32_ROOT=$S:$D/build/overlay:/
export _RLDN32_ROOT
cd $W
if $W/rt > $W/rt.out 2>&1; then :; else
	echo "build.sh: round trip:" >&2; cat $W/rt.out >&2; exit 1
fi
cat $W/rt.out
for x in wav aiff flac ogg opus; do
	$S$B/bin/sndfile-info t.$x > $W/info.out 2>&1 ||
		{ echo "build.sh: sndfile-info t.$x:" >&2; cat $W/info.out >&2; exit 1; }
	perl -ne 'chomp; push @a, $_ if /^(Format|Frames|Duration) /; END { print "@a\n" }' $W/info.out | sed "s/^/t.$x: /"
done
)	# no "|| exit 1": it would turn off set -e in the subshell
for f in bin/sndfile-info lib32/libsndfile.so.*.*; do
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
mkdir -p src/brim_libsndfile
cp $D/dl/libsndfile-$V.tar.xz $K/libsndfile-$V-irix.patch src/brim_libsndfile/
