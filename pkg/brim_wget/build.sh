#!/bin/sh
# build.sh: build GNU Wget 1.25.0 for brim_wget with MIPSpro c99 and
# brim_gmake, against brim_libressl, brim_zlib and brim_pcre2, and
# install it in stage/brim_wget.
# CHECK=1 also runs the test suite (results in build/wget/check.log;
# see the comment there for PERL5LIB).
set -e
V=1.25.0
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_wget
S=$D/stage/brim_wget
B=/usr/brimbelle
W=$D/build/wget
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
# only the .pc files of brimbelle
PKG_CONFIG_PATH=$B/lib32/pkgconfig; PKG_CONFIG_LIBDIR=$B/lib32/pkgconfig
export PKG_CONFIG_PATH PKG_CONFIG_LIBDIR
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/wget-$V.tar.gz | tar xf -
cd wget-$V
# upstream commit aaec8d52: LibreSSL 4 has no SSLv3_client_method
GIT_CEILING_DIRECTORIES=$D/build git apply -p1 $K/wget-$V-aaec8d52.patch
# lib/stdckdint.in.h: MIPSpro 7.4.4m drops the ! in !(bool)x (gnulib's
# ckd_add() and others); src/wget.h: no arithmetic on a void pointer
GIT_CEILING_DIRECTORIES=$D/build git apply -p1 $K/wget-$V-irix.patch

CC=c99 \
CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196" \
CPPFLAGS="-I$B/include" \
LDFLAGS="-n32 -L$B/lib32 -rpath $B/lib32" \
bash ./configure --prefix=$B --sysconfdir=$B/etc \
	--with-ssl=openssl --with-openssl=yes --with-zlib --enable-pcre2 \
	--disable-pcre --disable-nls --disable-iri --without-libpsl \
	--without-metalink --without-cares --without-libuuid \
	> $W/configure.log 2>&1 || { tail -30 $W/configure.log >&2; exit 1; }
if egrep 'usr/local|nekoware' src/Makefile > /dev/null; then
	echo "build.sh: src/Makefile names /usr/local or Nekoware" >&2; exit 1
fi
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
src/wget --version | sed -n 1,12p

# the unit tests (src) and the tests in Perl (tests); not fuzz/ (one
# fuzzer does not compile with MIPSpro, and it stopped "gmake check"
# before the tests) nor testenv/ (Python 3). The tests need brim_perl
# (configure finds the perl 5.004 of IRIX) and, for the HTTP tests,
# HTTP::Daemon and its modules (HTTP-Daemon, HTTP-Message, HTTP-Date,
# URI, LWP-MediaTypes, IO-HTML, Encode-Locale, Clone): give their
# directory in PERL5LIB, as build/tmp/perl5/lib/perl5 here.
if [ -n "$CHECK" ]; then
	(gmake -C src check && gmake -C tests check PERL=$B/bin/perl) \
	    > $W/check.log 2>&1 || true
	egrep '^# (TOTAL|PASS|SKIP|XFAIL|FAIL|XPASS|ERROR)|^(FAIL|ERROR):' \
	    $W/check.log
fi

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || {
	tail -30 $W/install.log >&2; exit 1; }
cd $S$B
# the system wgetrc is $B/etc/wgetrc, not /usr/local/etc/wgetrc (the
# info manual keeps it as the example of the default: brim_wget.stray)
for f in etc/wgetrc share/man/man1/wget.1; do
	sed "s,/usr/local/etc/wgetrc,$B/etc/wgetrc,g" $f > $f.new
	mv $f.new $f
done
chmod 644 etc/wgetrc share/man/man1/wget.1
strip bin/wget
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
elfdump -Dl bin/wget | egrep 'lib'
find . -type f -print
mkdir -p src/brim_wget
cp $D/dl/wget-$V.tar.gz $K/wget-$V-aaec8d52.patch $K/wget-$V-irix.patch src/brim_wget/
