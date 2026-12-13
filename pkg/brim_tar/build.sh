#!/bin/sh
# build.sh: build GNU tar 1.35 for brim_tar with MIPSpro, brim_bash and
# brim_gmake, and install it in stage/brim_tar.
# CHECK=1 also runs the test suite (results in build/tar/check.log).
set -e
V=1.35
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_tar
S=$D/stage/brim_tar
B=/usr/brimbelle
W=$D/build/tar
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/tar-$V.tar.gz | tar xf -
cd tar-$V
# gnulib stdckdint.h: MIPSpro drops "!" applied to a (bool) cast;
# %jd, %ju, %zu (unknown to the IRIX printf) in lib/ and tests/genfile.c;
# tests/checkseekhole.c: EX_OK is a macro in the IRIX <unistd.h>
patch -p1 -s < $K/tar-$V-irix.patch
find . -name '*.orig' -print | xargs rm -f

# time_t is 32 bits in IRIX n32: --disable-year2038.
# Remote archives use the IRIX rmt (/etc/rmt), found on any IRIX host.
CC=c99 CFLAGS="-n32 -mips4 -O2 -diag_error 1035,1196" LDFLAGS=-n32 \
bash ./configure --prefix=$B --disable-nls --disable-dependency-tracking \
	--without-selinux --without-posix-acls --without-xattrs \
	--disable-year2038 --with-rmt=/etc/rmt
gmake

if [ -n "$CHECK" ]; then
	gmake check > $W/check.log 2>&1 || true
	egrep '^[0-9]+ tests|^ERROR|tests were successful|unexpected|expected fail|skipped' $W/check.log || true
fi

rm -rf $S
gmake install DESTDIR=$S
cd $S$B
rm -rf share/info libexec
/usr/bin/strip bin/tar
ln -s tar bin/gtar
mkdir -p src/brim_tar
cp $D/dl/tar-$V.tar.gz $K/tar-$V-irix.patch src/brim_tar/
