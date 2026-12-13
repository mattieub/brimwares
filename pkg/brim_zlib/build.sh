#!/bin/sh
# build.sh: build zlib 1.4 for brim_zlib and install it in stage/brim_zlib.
# MIPSpro 7.4.4m, n32, MIPS IV. gmake comes from Nekoware at build time
# only: nothing built here depends on Nekoware.
set -e
V=1.4
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
S=$D/stage/brim_zlib
PATH=$PATH:/usr/nekoware/bin; export PATH

cd $D/build
rm -rf zlib-$V
gzip -dc $D/dl/zlib-$V.tar.gz | tar xf -
cd zlib-$V

# HAVE_VSNPRINTF: cc is a C89 compiler, so zlib would think vsnprintf is
# missing and disable gzprintf(). IRIX has it; its pre-C99 return value
# does not matter, gzprintf() detects truncation by itself.
CC=cc CFLAGS="-n32 -mips4 -O2 -DHAVE_VSNPRINTF" \
LDSHARED="cc -n32 -mips4 -shared -soname libz.so.1" \
	./configure --prefix=/usr/brimbelle --libdir=/usr/brimbelle/lib32
gmake
gmake test

rm -rf $S
gmake install DESTDIR=$S
mkdir -p $S/usr/brimbelle/src
cp $D/dl/zlib-$V.tar.gz $S/usr/brimbelle/src/
