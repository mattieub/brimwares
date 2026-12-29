#!/bin/sh
# build.sh: build FLAC 1.5.0 for brim_flac with MIPSpro, brim_bash and
# brim_gmake, against brim_libogg, and install it in stage/brim_flac.
# CHECK=1 also runs the test suite (results in build/flac/check.log).
set -e
V=1.5.0
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_flac
S=$D/stage/brim_flac
B=/usr/brimbelle
W=$D/build/flac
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
xz -dc $D/dl/flac-$V.tar.xz | tar xf -
cd flac-$V
# two refusals of MIPSpro: the public functions of bitwriter.c defined
# "inline", and "-I DIR" for a DIR that does not exist; and the test
# generator, which the fputc of IRIX stops (EOF returned for -1): see
# the patch
/usr/sbin/patch -p1 -s < $K/flac-$V-irix.patch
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
# -Wl,-rpath: libtool takes a bare -rpath for its own option; libFLAC
#   needs the RPATH /usr/brimbelle/lib32 for libogg.so.1.
# --disable-cpplibs: no libFLAC++ (MIPSpro CC has no C++11, and nothing
#   of brimbelle needs it).
# --disable-stack-smash-protection, --disable-fortify-source: options of
#   gcc, which MIPSpro would take with a warning only.
# --disable-doxygen-docs: the HTML API documentation is not installed.
# --with-ogg-*: ogg.m4 would take $prefix/lib (not lib32); libogg comes
#   from the overlay when it is not installed yet.
# Multithreading (flac -j) with the pthreads of IRIX.
case " $OVUSED " in *" brim_libogg "*) O=$OV ;; *) O=$B ;; esac
CC="c99 -n32" CFLAGS="$F" CXX=CC \
LDFLAGS="-L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 \
	--disable-dependency-tracking --enable-shared --enable-static \
	--disable-cpplibs --disable-stack-smash-protection \
	--disable-fortify-source --disable-doxygen-docs --disable-examples \
	--disable-version-from-git --disable-oggtest \
	--with-ogg-libraries=$O/lib32 --with-ogg-includes=$O/include
egrep '^(CFLAGS|OGG_CFLAGS|OGG_LIBS|LIBS|CC) =' Makefile
egrep '^#define (HAVE_PTHREAD|FLAC__HAS_OGG|WORDS_BIGENDIAN|CPU_IS_BIG_ENDIAN|ENABLE_64_BIT_WORDS|HAVE_FSEEKO)' config.h
egrep '^#define CPU_IS_BIG_ENDIAN 1' config.h > /dev/null ||
	{ echo "build.sh: not big-endian" >&2; exit 1; }
egrep '^#define FLAC__HAS_OGG 1' config.h > /dev/null ||
	{ echo "build.sh: no Ogg FLAC" >&2; exit 1; }
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`"
egrep 'cc-[0-9]+ c99: WARNING' $W/make.log | sed 's/.*\(cc-[0-9]*\).*/\1/' | sort | uniq -c || true

if [ -n "$CHECK" ]; then
	# the test scripts are #!/bin/sh -e and use $( ): the sh of IRIX (ksh88)
	# takes them only with _XPG=1; run them with bash instead
	perl -pi -e 's|^#!/bin/sh -e|#!'$B'/bin/bash -e|' test/*.sh
	if gmake check > $W/check.log 2>&1; then r=PASS; else r=FAIL; fi
	echo "$r: gmake check" | tee -a $W/check.log
	egrep 'All tests passed|FAILED|ERROR|rror' $W/check.log | sort | uniq -c | sort -rn | sed 20q || true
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
/usr/bin/strip bin/flac bin/metaflac
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi

# the staged programs and libraries: a WAV file of 3 s of noise and tones,
# 16 and 24 bits, encoded to FLAC and to Ogg FLAC at levels 0, 5 and 8
# (and with 2 threads), decoded and compared byte for byte; metaflac
# reads the MD5 and sets a tag
(
# rld searches the RPATH (/usr/brimbelle/lib32) before
# LD_LIBRARYN32_PATH: the stage and the overlay go first in the root path
# of rld instead, or an installed library would be the one tested
_RLDN32_ROOT=$S:$D/build/overlay:/
export _RLDN32_ROOT
cd $W
perl -e '
	for $bits (16, 24) {
		open F, ">t$bits.wav" or die; binmode F;
		open R, ">t$bits.raw" or die; binmode R;
		$n = 3 * 44100; $ba = 2 * $bits / 8; $len = $n * $ba;
		print F "RIFF", pack ("V", 36 + $len), "WAVEfmt ",
			pack ("VvvVVvv", 16, 1, 2, 44100, 44100 * $ba, $ba, $bits),
			"data", pack ("V", $len);
		srand (1);
		$max = (1 << ($bits - 1)) - 1;
		for $i (0 .. $n - 1) {
			for $c (0, 1) {
				$v = int (0.3 * $max * sin (6.2831853 * ($c ? 997 : 440) * $i / 44100)
					+ (rand () - 0.5) * 0.1 * $max);
				$v += 1 << $bits if $v < 0;
				$s = $bits == 16 ? pack ("v", $v)
					: pack ("v", $v & 0xffff) . chr ($v >> 16);
				print F $s; print R $s;
			}
		}
		close F; close R;
	}'
for b in 16 24; do
	for o in -0 -5 -8 "-8 -j2" "--ogg -5"; do
		rm -f t.flac t.oga t.out.raw
		case "$o" in --ogg*) x=t.oga ;; *) x=t.flac ;; esac
		$S$B/bin/flac -s $o -o $x t$b.wav
		# (raw: the WAV header that flac writes for 24 bits is not that of
		# the input, WAVE_FORMAT_EXTENSIBLE)
		$S$B/bin/flac -s -d --force-raw-format --endian=little --sign=signed \
			-o t.out.raw $x
		cmp t$b.raw t.out.raw ||
			{ echo "build.sh: flac $o, $b bits: decoded file differs" >&2; exit 1; }
		echo "flac $o, $b bits: `ls -l $x | awk '{ print $5 }'` bytes, decoded identical"
	done
done
$S$B/bin/flac -s -8 -o t.flac t16.wav
$S$B/bin/metaflac --set-tag=TITLE=noise t.flac
$S$B/bin/metaflac --show-tag=TITLE --show-md5sum t.flac
$S$B/bin/metaflac --show-tag=TITLE t.flac | egrep '^TITLE=noise$' > /dev/null ||
	{ echo "build.sh: metaflac tag lost" >&2; exit 1; }
)	# no "|| exit 1": it would turn off set -e in the subshell
for f in bin/flac bin/metaflac lib32/libFLAC.so.*.*; do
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
mkdir -p src/brim_flac
cp $D/dl/flac-$V.tar.xz $K/flac-$V-irix.patch src/brim_flac/
