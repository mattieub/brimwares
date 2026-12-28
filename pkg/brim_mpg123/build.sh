#!/bin/sh
# build.sh: build mpg123 1.34.1 for brim_mpg123 with MIPSpro, brim_bash
# and brim_gmake, and install it in stage/brim_mpg123.
# CHECK=1 also runs the test suite (results in build/mpg123/check.log).
set -e
V=1.34.1
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_mpg123
S=$D/stage/brim_mpg123
B=/usr/brimbelle
W=$D/build/mpg123
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
F="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196"

rm -rf $W
mkdir -p $W
cd $W
bzip2 -dc $D/dl/mpg123-$V.tar.bz2 | tar xf -
cd mpg123-$V
# %zu and %td, unknown to the IRIX printf (it prints without end), and two
# files that ask for POSIX or X/Open, which hides on IRIX what they need
# (see the patch)
/usr/sbin/patch -p1 -s < $K/mpg123-$V-irix.patch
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
# -L/-Wl,-rpath: the programs link with libmpg123, libout123 and
#   libsyn123, found at run time in /usr/brimbelle/lib32.
# --with-cpu=generic_fpu: the floating-point decoder in C (no assembly
#   for MIPS).
# --with-audio=sgi --disable-modules: the output of out123 and mpg123 is
#   the IRIX audio library (libaudio), built into libout123 (no loadable
#   modules).
CC="c99 -n32" CFLAGS="$F" \
LDFLAGS="-L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 \
	--disable-dependency-tracking --enable-shared --enable-static \
	--with-cpu=generic_fpu --with-audio=sgi --with-default-audio=sgi \
	--disable-modules
egrep '^(CFLAGS|LIBS|CC) =' Makefile
egrep '^#define (OPT_|REAL_IS_|DEFAULT_OUTPUT_MODULE|NETWORK|IPV6|LFS_|HAVE_SIGNAL_H|WORDS_BIGENDIAN|SIZEOF_OFF_T)' src/config.h || true
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`"
egrep 'cc-[0-9]+ c99: WARNING' $W/make.log | sed 's/.*\(cc-[0-9]*\).*/\1/' | sort | uniq -c || true

if [ -n "$CHECK" ]; then
	# the test scripts are #!/bin/sh and use $( ): the sh of IRIX (ksh88)
	# takes it only with _XPG=1
	if _XPG=1 gmake check > $W/check.log 2>&1; then r=PASS; else r=FAIL; fi
	echo "$r: gmake check" | tee -a $W/check.log
	egrep '^# (TOTAL|PASS|SKIP|XFAIL|FAIL|XPASS|ERROR)|^(FAIL|ERROR|XPASS):' \
		$W/check.log || true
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
chmod 755 lib32/lib*.so.*
for f in bin/*; do
	if sed 1q $f | egrep '^#!' > /dev/null; then :; else /usr/bin/strip $f; fi
done
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi

# the staged libraries and programs: sweep.mp3 of the tests decoded by a
# program built like a user's (libmpg123: format, length, level), and by
# mpg123 into a WAV file; out123 lists its output modules
cat > $W/rt.c <<'EOC'
#include <math.h>
#include <stdio.h>
#include <mpg123.h>
int main (int argc, char **argv)
{
	mpg123_handle *m;
	unsigned char buf[16384];
	size_t done;
	long rate, total = 0;
	int ch, enc, e;
	double pow = 0;
	if (argc != 2)
		return 1;
	if ((m = mpg123_new (NULL, &e)) == NULL)
		return fprintf (stderr, "mpg123_new: %s\n", mpg123_plain_strerror (e)), 1;
	mpg123_param (m, MPG123_ADD_FLAGS, MPG123_FORCE_FLOAT, 0.);
	if (mpg123_open (m, argv[1]) != MPG123_OK
	    || mpg123_getformat (m, &rate, &ch, &enc) != MPG123_OK)
		return fprintf (stderr, "%s: %s\n", argv[1], mpg123_strerror (m)), 1;
	if (enc != MPG123_ENC_FLOAT_32)
		return fprintf (stderr, "not float output: %d\n", enc), 1;
	while ((e = mpg123_read (m, buf, sizeof buf, &done)) == MPG123_OK
	       || e == MPG123_NEW_FORMAT || (e == MPG123_DONE && done > 0)) {
		float *f = (float *) buf;
		size_t i;
		for (i = 0; i < done / sizeof (float); i++)
			pow += (double) f[i] * f[i];
		total += done / sizeof (float) / ch;
		if (e == MPG123_DONE)
			break;
	}
	if (e != MPG123_DONE)
		return fprintf (stderr, "mpg123_read: %s\n", mpg123_strerror (m)), 1;
	printf ("libmpg123 %s: %ld Hz, %d channel(s), %ld samples, level %.1f dB\n",
		mpg123_distversion (NULL, NULL, NULL), rate, ch, total,
		10 * log10 (pow / (total * ch)));
	mpg123_delete (m);
	return total == 0 || pow == 0;
}
EOC
c99 -n32 -mips4 -O2 -diag_error 1196 -I$S$B/include -o $W/rt $W/rt.c \
	-L$S$B/lib32 -lmpg123 -lm -rpath $B/lib32
(
# rld searches the RPATH (/usr/brimbelle/lib32) before
# LD_LIBRARYN32_PATH: the stage and the overlay go first in the root path
# of rld instead, or an installed library would be the one tested
_RLDN32_ROOT=$S:$D/build/overlay:/
export _RLDN32_ROOT
T=$W/mpg123-$V/src/tests/sweep.mp3
if $W/rt $T > $W/rt.out 2>&1; then :; else
	echo "build.sh: decoding:" >&2; cat $W/rt.out >&2; exit 1
fi
cat $W/rt.out
bin/mpg123 -q -w $W/sweep.wav $T
ls -l $W/sweep.wav | awk '{ print "mpg123 -w: " $5 " bytes" }'
# the messages of mpg123 (a %zu printed by the IRIX printf never ended)
perl -e 'alarm 60; exec @ARGV' bin/mpg123 -t -v $T > $W/verbose.out 2>&1 ||
	{ echo "build.sh: mpg123 -t -v:" >&2; tail -c 300 $W/verbose.out >&2; exit 1; }
egrep '^Playing MPEG stream 1 of 1: ' $W/verbose.out ||
	{ echo "build.sh: mpg123 -t -v: no \"Playing\" line" >&2; exit 1; }
bin/out123 --list-modules > $W/modules.out 2>&1 || true
cat $W/modules.out
egrep 'sgi' $W/modules.out > /dev/null ||
	{ echo "build.sh: no sgi output module" >&2; exit 1; }
)	# no "|| exit 1": it would turn off set -e in the subshell
for f in bin/mpg123 bin/out123 lib32/lib*.so.*.*; do
	echo "== $f"; elfdump -L $f | egrep 'SONAME|RPATH|NEEDED'
	if elfdump -L $f | egrep "RPATH.*($D|build/|stage/)" > /dev/null; then
		echo "build.sh: $f: RPATH into the build tree" >&2; exit 1
	fi
done
mkdir -p src/brim_mpg123
cp $D/dl/mpg123-$V.tar.bz2 $K/mpg123-$V-irix.patch src/brim_mpg123/
