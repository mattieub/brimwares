#!/bin/sh
# build.sh: build curl 8.24.0 for brim_curl and install it in stage/brim_curl.
# MIPSpro 7.4.4m cc (curl is C89), n32, MIPS IV, shared library, against
# the installed brim_libressl and brim_zlib (/usr/brimbelle).
# GNU bash, sed and gmake come from Nekoware at build time only.
# CHECK=1 build.sh also runs the test suite.
set -e
V=8.24.0
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_curl
S=$D/stage/brim_curl
B=/usr/brimbelle
# GNU sed first: libtool truncates its commands with the IRIX sed.
# brim openssl before the old Nekoware one: the tests make their certificates
PATH=$B/bin:/usr/nekoware/bin:$PATH; export PATH
# only the brim .pc files: Nekoware has an old OpenSSL and an old libcurl
PKG_CONFIG_PATH=$B/lib32/pkgconfig; PKG_CONFIG_LIBDIR=$B/lib32/pkgconfig
export PKG_CONFIG_PATH PKG_CONFIG_LIBDIR

cd $D/build
rm -rf curl-$V
gzip -dc $D/dl/curl-$V.tar.gz | tar xf -
cd curl-$V
# tests only: IRIX has no setenv(), its find has no "-exec ... {} +"
/usr/sbin/patch -p1 < $K/curl-$V-irix-tests.patch
# MIPSpro 7.4.4m drops the ! in !(bool)x: two lib macros without the cast
/usr/sbin/patch -p1 < $K/curl-$V-mipspro.patch
if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi

# -diag_error 1035: MIPSpro only warns on #error, which fools configure tests
# -diag_error 1196: implicit declarations are errors
CONFIG_SHELL=/usr/nekoware/bin/bash MAKE=gmake CC=cc \
CFLAGS="-n32 -mips4 -O2 -diag_error 1035,1196" \
CPPFLAGS="-I$B/include" \
LDFLAGS="-n32 -L$B/lib32 -rpath $B/lib32" \
LIBS="-lpthread" \
	/usr/nekoware/bin/bash ./configure --prefix=$B --libdir=$B/lib32 \
	--enable-shared --disable-static --disable-dependency-tracking \
	--with-openssl=$B --with-zlib=$B \
	--with-ca-bundle=$B/etc/ssl/cert.pem --without-ca-path \
	--enable-threaded-resolver --enable-ipv6 \
	--without-libpsl --without-brotli --without-zstd --without-libidn2 \
	--without-nghttp2 --without-nghttp3 --without-ngtcp2 \
	--without-libssh --without-libssh2 --without-librtmp \
	--disable-ldap --disable-ldaps
gmake
# the tests need Digest::SHA, missing from the Nekoware perl 5.8.9
if [ -n "$CHECK" ]; then PERL5LIB=$D/tools/perl5.8 gmake -k test-nonflaky > ../curl-check.log 2>&1 || true; fi

rm -rf $S
gmake install DESTDIR=$S
rm -f $S$B/lib32/*.la
# libtool cannot relink curl for DESTDIR while libcurl is not installed in
# $B/lib32: it installs its wrapper script. Link it again with the run path
# $B/lib32 only (libtool's adds the build directory first).
cd src
rm -f curl .libs/curl
L=`gmake V=1 curl 2>&1 | sed -n 's/^libtool: link: //p'`
L=`echo "$L" | sed "s| -o \.libs/curl | -o .libs/curl.inst |; s|-Wl,-rpath -Wl,[^ ]*|-Wl,-rpath -Wl,$B/lib32|"`
eval "$L"
cp .libs/curl.inst $S$B/bin/curl
chmod 755 $S$B/bin/curl
cd ..
# wcurl needs a POSIX shell newer than the IRIX /bin/sh (ksh88): not shipped
rm -f $S$B/bin/wcurl $S$B/share/man/man1/wcurl.1
# libtool installs them 0644; IRIX shared objects are usually 0755
chmod 755 $S$B/lib32/lib*.so.*.*
mkdir -p $S$B/src/brim_curl
cp $D/dl/curl-$V.tar.gz $K/curl-$V-irix-tests.patch $K/curl-$V-mipspro.patch \
	$S$B/src/brim_curl/
