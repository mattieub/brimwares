#!/bin/sh
# build.sh: build zlib 1.4 for brim_zlib and install it in stage/brim_zlib.
# MIPSpro 7.4.4m, n32, MIPS IV, scheduled for the R12000. gmake of
# brim_gmake: nothing of Nekoware at build time nor at run time.
set -e
V=1.4
D=${BRIM:-$HOME/brimbelle}
B=/usr/brimbelle
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
S=$D/stage/brim_zlib
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

cd $D/build
rm -rf zlib-$V
gzip -dc $D/dl/zlib-$V.tar.gz | tar xf -
cd zlib-$V

# HAVE_VSNPRINTF: cc is a C89 compiler, so zlib would think vsnprintf is
# missing and disable gzprintf(). IRIX has it; its pre-C99 return value
# does not matter, gzprintf() detects truncation by itself.
# -TARG:proc=r12000: the scheduling does not depend on the
# /etc/compiler.defaults of the build system.
# _SGI_MP_SOURCE: errno is (*__oserror()), the errno of the thread in a
# program linked with libpthread (the rule of brimbelle for libraries).
CC=cc CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -DHAVE_VSNPRINTF" \
LDSHARED="cc -n32 -mips4 -shared -soname libz.so.1" \
	./configure --prefix=$B --libdir=$B/lib32
gmake
gmake test

rm -rf $S
gmake install DESTDIR=$S
# the library sets errno through (*__oserror()) only
s=`elfdump -Dt $S$B/lib32/libz.so.1 | egrep " (errno|__oserror)$" | sed 's/.* //' | sort -u | tr "\n" " "`
case "$s" in
""|"__oserror ") ;;
*) echo "build.sh: libz.so uses the global errno ($s)" >&2; exit 1 ;;
esac
mkdir -p $S$B/src
cp $D/dl/zlib-$V.tar.gz $S$B/src/
