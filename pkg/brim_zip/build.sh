#!/bin/sh
# build.sh: build Zip 3.0 (Info-ZIP) with the Debian patches for
# brim_zip, with MIPSpro c99 and brim_gmake, and install it in
# stage/brim_zip. bzip2 (method 12) comes from a static libbz2 built
# from bzip2-1.0.8 with BZ_NO_STDIO, as Zip recommends.
set -e
V=30
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_zip
S=$D/stage/brim_zip
B=/usr/brimbelle
W=$D/build/zip
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
DEB=zip_3.0-16.debian.tar.xz
F="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE"

rm -rf $W
mkdir -p $W/bz2
cd $W
gzip -dc $D/dl/zip$V.tar.gz | tar xf -
xz -dc $D/dl/$DEB | tar xf -
gzip -dc $D/dl/bzip2-1.0.8.tar.gz | tar xf -

# the libbz2 that Zip links: BZ_NO_STDIO, Zip reports the errors
cd bzip2-1.0.8
for o in blocksort huffman crctable randtable compress decompress bzlib; do
	c99 $F -DBZ_NO_STDIO -c $o.c -o $W/bz2/$o.o
done
ar cq $W/bz2/libbz2.a $W/bz2/*.o
cp bzlib.h $W/bz2/

cd $W/zip$V
# the Debian series, but fix-build-with-gcc-14, which turns the
# configure checks off and assumes the functions of glibc
for p in `cat $W/debian/patches/series`; do
	case $p in fix-build-with-gcc-14.patch) continue ;; esac
	GIT_CEILING_DIRECTORIES=$D/build git apply -p1 --whitespace=nowarn $W/debian/patches/$p
done
# zipsplit.c: a bin number stored as 32 bits in a 64-bit uzoff_t: on a
# big-endian system zipsplit read back the size and crashed
GIT_CEILING_DIRECTORIES=$D/build git apply -p1 $K/zip$V-irix.patch

# unix/configure tests functions with programs that have no prototypes:
# it runs without -diag_error (else it would find none), which is added
# for the build
LDFLAGS="-n32" sh unix/configure c99 "-I. -DUNIX $F" $W/bz2 \
	> $W/configure.log 2>&1
cat flags >> $W/configure.log
sed 's/CFLAGS="/CFLAGS="-diag_error 1035,1196 /' flags > flags.new
mv flags.new flags
eval gmake -f unix/Makefile zips `cat flags` > $W/make.log 2>&1 || {
	tail -30 $W/make.log >&2; exit 1; }
./zip -v | sed -n 1,40p

rm -rf $S
mkdir -p $S$B/bin $S$B/share/man/man1
for p in zip zipcloak zipnote zipsplit; do
	cp $p $S$B/bin/
	cp man/$p.1 $S$B/share/man/man1/
done
cd $S$B
chmod 755 bin/*
chmod 644 share/man/man1/*
strip bin/*
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
elfdump -Dl bin/zip | egrep 'lib'
mkdir -p src/brim_zip
cp $D/dl/zip$V.tar.gz $D/dl/$DEB $D/dl/bzip2-1.0.8.tar.gz \
	$K/zip$V-irix.patch src/brim_zip/
