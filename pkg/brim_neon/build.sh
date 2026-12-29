#!/bin/sh
# build.sh: build neon 0.37.1 for brim_neon with MIPSpro, brim_bash and
# brim_gmake, against brim_libressl, brim_expat and brim_zlib, and install
# it in stage/brim_neon.
# CHECK=1 also runs the test suite (results in build/neon/check.log).
set -e
V=0.37.1
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) and the tests write their temporary
# files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_neon
S=$D/stage/brim_neon
B=/usr/brimbelle
W=$D/build/neon
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
PKG_CONFIG_PATH=$B/lib32/pkgconfig:$B/share/pkgconfig
export PKG_CONFIG_PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
F="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196"

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/neon-$V.tar.gz | tar xf -
cd neon-$V
# The IRIX patch: src/ne_openssl.c took the STORE API of OpenSSL 1.1.1
# (openssl/store.h) for any OPENSSL_VERSION_NUMBER from 0x10101000, which
# LibreSSL gives (0x20000000L) without having it: not with LibreSSL, and
# ne_ssl_clicert_fromuri() then fails with ENOTSUP, as in neon after
# 0.37.1, instead of being left undefined; ne_vstrhash() returns NULL
# for flags without a known algorithm before EVP_DigestInit(), which
# fails then in OpenSSL but calls through the NULL type in LibreSSL
# (string-tests died of SIGSEGV); without timegm() (IRIX), the times of
# certificates (ASN1_TIME_to_tm(), in UTC) went through mktime() as
# local times, off by the offset of the time zone: mktime() of standard
# time minus timezone (checked in summer and winter, and at the changes,
# in five zones); the client certificate is also set in the SSL_CTX
# (the TLS 1.3 client of LibreSSL never calls the client_cert_cb, and
# sent none); src/ne_socket.c: on a resumed session the chain of the
# peer is empty in LibreSSL (kept for the handshake only): the leaf
# certificate of the session instead ("SSL server did not present
# certificate" on the second connection); test/common/child.c: an empty
# initializer {} (GNU C, C23), an error for MIPSpro: {0};
# test/xmlreq.c: strlen() of string literals in a static initializer,
# which gcc folds and MIPSpro refuses (cc-1059): sizeof - 1;
# test/makekeys.sh, which makes the keys and certificates of the SSL
# tests: no "-rand FILE" (not an option of the openssl of LibreSSL, which
# seeds itself), the dates by perl, in UTC, instead of "date -d" (GNU),
# and for each openssl command a copy of openssl.conf with the values of
# its ${ENV::NAME} put in (LibreSSL does not expand them).
if [ -f $K/neon-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/neon-$V-irix.patch
	find . -name "*.orig" -print | xargs rm -f
fi

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (any program may load it with libpthread).
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# -OPT:IEEE_NaN_inf=ON: comparisons with NaN and infinity as IEEE 754
#   says (MIPSpro does not by default), as in every brimbelle library.
# -Wl,-rpath: libtool takes a bare -rpath for its own option; libneon
#   needs the RPATH /usr/brimbelle/lib32 for libssl, libexpat and libz.
# --with-ssl=openssl: LibreSSL (brim_libressl), which neon supports.
# --with-ca-bundle: the certificates of brim_libressl (the default path
#   of its libcrypto too), trusted by ne_ssl_trust_default_ca().
# --with-expat: the XML parser of the WebDAV functions (libxml2 would do
#   as well; expat is smaller).
# GSSAPI, Libntlm, libproxy and pakchois (PKCS#11) are not in brimbelle:
#   turned off, not left to what configure finds.
# --disable-ld-version-script: the ld of IRIX has no GNU version scripts.
CC="c99 -n32" CFLAGS="$F" CPPFLAGS="-I$B/include" \
LDFLAGS="-L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 \
	--enable-shared --enable-static \
	--with-ssl=openssl --with-ca-bundle=$B/etc/ssl/cert.pem --with-expat \
	--without-gssapi --without-libntlm --without-libproxy \
	--without-pakchois --disable-ld-version-script \
	> $W/configure.out 2>&1 || { tail -30 $W/configure.out >&2; exit 1; }
sed -n '/Configured to build/,$p' $W/configure.out
for c in NE_HAVE_SSL NE_HAVE_ZLIB NE_HAVE_DAV NE_HAVE_TS_SSL; do
	egrep "^#define $c 1" config.h > /dev/null ||
		echo "build.sh: $c not defined"
done
egrep "^#define (NE_HAVE_SSL|NE_HAVE_ZLIB|HAVE_OPENSSL|NE_SSL_CA_BUNDLE|HAVE_EXPAT|ENABLE_NLS|NE_FMT_)" config.h || true
egrep "^#define NE_HAVE_SSL 1" config.h > /dev/null ||
	{ echo "build.sh: no SSL" >&2; exit 1; }
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`"
egrep 'cc-[0-9]+ c99: WARNING' $W/make.log | sed 's/.*\(cc-[0-9]*\).*/\1/' | sort | uniq -c || true

if [ -n "$CHECK" ]; then
	# the test programs run against a server of their own, on the
	# loopback; the SSL tests make their keys with the openssl of
	# brim_libressl. KEEP_GOING=1: every program,
	# not only those before the first that fails. 3 failures are
	# expected (see TESTS in brim_neon.txt): request fail_excess_1xx
	# (TCP of IRIX over IPv6), ssl client_cert_provided and
	# cc_provided_dnames (TLS 1.3 client of LibreSSL)
	if KEEP_GOING=1 gmake check > $W/check.log 2>&1; then r=PASS; else r=FAIL; fi
	echo "$r: gmake check" | tee -a $W/check.log
	perl -ne "s/[\x08\r]+/\n/g; print" $W/check.log |
		egrep "passed|FAIL|SKIPPED|WARNING:|failed =>" | egrep -v "cc-[0-9]+ c99" || true
fi

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -30 $W/install.log >&2; exit 1; }
cd $S$B
rm -f lib32/*.la
rm -rf share/doc
chmod 755 lib32/lib*.so.*
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in lib32/libneon.so.*.*; do
	echo "== $f"; elfdump -L $f | egrep 'SONAME|RPATH|NEEDED'
	if elfdump -L $f | egrep "RPATH.*($D|build/|stage/)" > /dev/null; then
		echo "build.sh: $f: RPATH into the build tree" >&2; exit 1
	fi
	if elfdump -L $f | egrep "RPATH.*$B/lib32" > /dev/null; then :; else
		echo "build.sh: $f: no RPATH $B/lib32" >&2; exit 1
	fi
done
sh $S$B/bin/neon-config --version
for s in ssl zlib dav ts_ssl; do
	if sh $S$B/bin/neon-config --support $s; then echo "neon-config: $s"; else echo "neon-config: no $s"; fi
done
mkdir -p src/brim_neon
cp $D/dl/neon-$V.tar.gz src/brim_neon/
if [ -f $K/neon-$V-irix.patch ]; then cp $K/neon-$V-irix.patch src/brim_neon/; fi
