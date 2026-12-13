#!/bin/sh
# build.sh: build LibreSSL 4.4.1 for brim_libressl and install it in
# stage/brim_libressl. gcc 4.7.1, n32, MIPS IV, shared libraries.
#
# Not MIPSpro: MIPSpro 7.4.4m misplaces C99 designated initializers in
# arrays of structures or arrays after a gap in the indices (any -O level),
# and LibreSSL uses them (TLS 1.3 handshake table, Ed25519...): wrong code,
# no diagnostic. gcc 4.7 is configured --disable-shared, so libgcc is linked
# in statically and the result needs nothing from Nekoware at run time.
# GNU bash, sed and gmake come from Nekoware at build time only.
# CHECK=1 build.sh also runs the test suite (about 2 hours on a R12000).
set -e
V=4.4.1
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libressl
S=$D/stage/brim_libressl
# GNU sed first: libtool truncates its commands with the IRIX sed
PATH=/usr/nekoware/bin:$PATH; export PATH

cd $D/build
rm -rf libressl-$V
gzip -dc $D/dl/libressl-$V.tar.gz | tar xf -
cd libressl-$V
# IRIX: arc4random/getentropy on /dev/urandom, no MAP_ANON, endian.h, %zu
/usr/sbin/patch -p1 < $K/libressl-$V-irix.patch
# Public headers usable by MIPSpro programs (no __attribute__)
/usr/sbin/patch -p1 < $K/libressl-$V-mipspro-headers.patch
if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi

CONFIG_SHELL=/usr/nekoware/bin/bash CC=/usr/nekoware/gcc-4.7/bin/gcc \
CFLAGS="-mabi=n32 -mips4 -O2 -Werror=implicit-function-declaration" \
LIBS="-lpthread" \
	/usr/nekoware/bin/bash ./configure --disable-asm --enable-shared --disable-static \
	--prefix=/usr/brimbelle --libdir=/usr/brimbelle/lib32 \
	--with-openssldir=/usr/brimbelle/etc/ssl --disable-dependency-tracking
gmake
if [ -n "$CHECK" ]; then gmake -k check > ../libressl-check.log 2>&1 || true; fi

rm -rf $S
gmake install DESTDIR=$S
rm -f $S/usr/brimbelle/lib32/*.la
# libtool installs them 0644; IRIX shared objects are usually 0755
chmod 755 $S/usr/brimbelle/lib32/lib*.so.*.*
mkdir -p $S/usr/brimbelle/src/brim_libressl
cp $D/dl/libressl-$V.tar.gz $K/libressl-$V-irix.patch $K/libressl-$V-mipspro-headers.patch \
	$S/usr/brimbelle/src/brim_libressl/
