#!/bin/sh
# build.sh: build XZ Utils 5.8.5 for brim_xz with MIPSpro, brim_bash and
# brim_gmake, and install it in stage/brim_xz.
# CHECK=1 also runs the test suite (results in build/xz/check.log).
set -e
V=5.8.5
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_xz
S=$D/stage/brim_xz
B=/usr/brimbelle
W=$D/build/xz
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/xz-$V.tar.gz | tar xf -
cd xz-$V
# fsync() of a directory fails with EBADF on IRIX, as on AIX: xz then
# failed on every file it was not writing to standard output.
patch -p1 -s < $K/xz-$V-irix.patch
find . -name '*.orig' -print | xargs rm -f

# cc-3970 (pointer converted to an integer of the same size) is harmless
# in n32.
CF="-n32 -mips4 -TARG:proc=r12000 -O2 -diag_error 1035,1196 -woff 3970"
# IRIX has a <sys/endian.h>, but not the BSD one with bswap16() and
# others, which xz then uses (tuklib_integer.h): ignore it, xz has its
# own byte swapping. dirname() is in libgen on IRIX. The IRIX /bin/sh
# fails the POSIX shell test of configure, /bin/ksh passes it: xzgrep,
# xzdiff and xzmore use it (otherwise brim_bash, CONFIG_SHELL).
ac_cv_header_sys_endian_h=no \
gl_cv_posix_shell=/bin/ksh \
LIBS=-lgen \
CC=c99 CFLAGS="$CF" \
LDFLAGS=-n32 bash ./configure --prefix=$B --libdir=$B/lib32 \
	--disable-dependency-tracking --disable-nls --enable-shared \
	--enable-static

# MIPSpro -O2 miscompiles four files of liblzma (found by linking it
# from a mix of -O0 and -O2 objects): at -O2, lzma_decoder.c and
# lzma2_decoder.c break the decoder tests, lzma_encoder_optimum_normal.c
# (presets 4 to 9) breaks test_raw, and lzma_encoder_optimum_fast.c
# (presets 0 to 3) makes xz crash or never end. With the whole library
# at -O2, xz -6 never ended on a 2.6 MB file. These four are compiled at
# -O1 first; everything else is -O2.
(cd src/liblzma && gmake CFLAGS="`echo $CF | sed 's/-O2/-O1/'`" \
	liblzma_la-lzma_decoder.lo liblzma_la-lzma2_decoder.lo \
	liblzma_la-lzma_encoder_optimum_normal.lo \
	liblzma_la-lzma_encoder_optimum_fast.lo)
gmake

if [ -n "$CHECK" ]; then
	if gmake check > $W/check.log 2>&1; then r=PASS; else r=FAIL; fi
	echo "$r: gmake check" | tee -a $W/check.log
	egrep '^(PASS|FAIL|SKIP|XFAIL|ERROR):|^# ' $W/check.log || true
fi

rm -rf $S
gmake install DESTDIR=$S
# libtool cannot relink against DESTDIR on IRIX: it installed its wrapper
# scripts. Link the programs against the staged library, with
# /usr/brimbelle/lib32 as their only rpath.
L="c99 $CF -L$S$B/lib32"
T="../../lib/libgnu.a -llzma -lpthread -lgen -rpath $B/lib32"
(cd src/xz && $L -o $S$B/bin/xz xz-*.o $T)
(cd src/xzdec && $L -o $S$B/bin/xzdec xzdec-*.o $T)
(cd src/xzdec && $L -o $S$B/bin/lzmadec lzmadec-*.o $T)
(cd src/lzmainfo && $L -o $S$B/bin/lzmainfo lzmainfo-*.o $T)
cd $S$B
rm -f lib32/*.la
rm -rf share/doc
# translated man pages: IRIX man does not look for them
for d in share/man/*; do
	case $d in share/man/man[0-9]) ;; *) rm -rf $d ;; esac
done
# libtool must not have installed its wrapper scripts
file bin/xz bin/xzdec bin/lzmadec bin/lzmainfo | grep 'script text' && \
	{ echo "build.sh: libtool wrapper script installed" >&2; exit 1; }
# xzless and lzless run less, which IRIX does not have
rm -f bin/xzless bin/lzless share/man/man1/xzless.1 share/man/man1/lzless.1
strip bin/xz bin/xzdec bin/lzmadec bin/lzmainfo
mkdir -p src/brim_xz
cp $D/dl/xz-$V.tar.gz $K/xz-$V-irix.patch src/brim_xz/
