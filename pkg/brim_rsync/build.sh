#!/bin/sh
# build.sh: build rsync 3.5.2 for brim_rsync with MIPSpro, brim_bash and
# brim_gmake, and install it in stage/brim_rsync.
# CHECK=1 also runs check.sh, the functional tests of brim_rsync
# (build/rsync/check*.log): the test suite of rsync (runtests.py) needs
# Python 3, which IRIX does not have. check.sh runs twice: with the
# built rsync on both sides of the transfers, then with an rsync built
# at -O0 on the other side (MIPSpro -O2 has miscompiled other packages).
set -e
V=3.5.2
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_rsync
S=$D/stage/brim_rsync
B=/usr/brimbelle
W=$D/build/rsync
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
CONFIG_SHELL=$B/bin/bash
export PATH CONFIG_SHELL

build() {	# DIR OPT: build rsync in $W/DIR/rsync-$V, optimized with OPT
	mkdir -p $W/$1
	cd $W/$1
	gzip -dc $D/dl/rsync-$V.tar.gz | tar xf -
	cd rsync-$V
	# IRIX has neither O_NOFOLLOW nor the *at() calls (see the patch)
	/usr/sbin/patch -p1 -s < $K/rsync-$V-irix.patch
	if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi
	find . -name '*.orig' -print | xargs rm -f
	# not in brimbelle: openssl (rsync has its own MD4 and MD5), xxhash,
	# zstd, lz4, libidn2. The man pages are in the archive (md2man needs
	# Python 3). zlib and popt: the copies in rsync.
	CC=c99 \
	CFLAGS="-n32 -mips4 -TARG:proc=r12000 $2 -diag_error 1035,1196 -woff 3970" \
	LDFLAGS="-n32" \
	bash ./configure --prefix=$B --mandir=$B/share/man --disable-md2man \
		--disable-openssl --disable-xxhash --disable-zstd --disable-lz4 \
		--disable-idn > $W/configure-$1.log 2>&1 ||
		{ tail -30 $W/configure-$1.log; exit 1; }
	gmake > $W/make-$1.log 2>&1 || { tail -30 $W/make-$1.log; exit 1; }
	gmake wildtest > $W/make-wildtest-$1.log 2>&1
}

rm -rf $W
mkdir -p $W
build o2 -O2
egrep "^checking (whether to (support|use included|enable ipv6)|for iconv_open)" $W/configure-o2.log
R=$W/o2/rsync-$V
$R/rsync --version | sed -n '1,12p'

# a first check: a local copy, then the matching rules (wildtest)
mkdir -p $W/first/src/d
cp $R/rsync.c $R/rsync $W/first/src/
ln -s ../rsync.c $W/first/src/d/link
$R/rsync -a $W/first/src/ $W/first/dst
cmp $W/first/src/rsync.c $W/first/dst/rsync.c
cmp $W/first/src/rsync $W/first/dst/rsync
test "`ls -l $W/first/dst/d/link | sed 's/.* -> //'`" = ../rsync.c
(cd $R && ./wildtest wildtest.txt) | tail -3
rm -rf $W/first

if [ -n "$CHECK" ]; then
	build o0 -O0
	$B/bin/bash $K/check.sh $R/rsync $R/rsync > $W/check.log 2>&1 || true
	tail -4 $W/check.log
	$B/bin/bash $K/check.sh $R/rsync $W/o0/rsync-$V/rsync > $W/check-o0.log 2>&1 || true
	tail -4 $W/check-o0.log
fi

rm -rf $S
cd $R
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -30 $W/install.log; exit 1; }
# rsync-ssl is not installed: it always gives openssl s_client
# -verify_quiet and -verify_hostname, which the s_client of brim_libressl
# (LibreSSL 4.4.1) does not have, and without -verify_hostname it would
# not check the name of the server. rsync over ssh is the secure way.
rm -f $S$B/bin/rsync-ssl $S$B/share/man/man1/rsync-ssl.1
strip $S$B/bin/rsync
mkdir -p $S$B/src/brim_rsync
cp $D/dl/rsync-$V.tar.gz $D/dl/rsync-$V.tar.gz.asc $K/rsync-$V-irix.patch \
	$S$B/src/brim_rsync/
find $S -print | sed "s|^$S||" | sort
