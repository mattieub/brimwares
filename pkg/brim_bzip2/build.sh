#!/bin/sh
# build.sh: build bzip2 1.0.8 for brim_bzip2 with MIPSpro and brim_gmake,
# and install it in stage/brim_bzip2.
# CHECK=1 also runs the upstream tests and a few checks of the scripts.
set -e
V=1.0.8
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_bzip2
S=$D/stage/brim_bzip2
B=/usr/brimbelle
W=$D/build/bzip2
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/bzip2-$V.tar.gz | tar xf -
cd bzip2-$V
# bzdiff: no mktemp command on IRIX; bzgrep: $( ) needs /bin/ksh
patch -p1 -s < $K/bzip2-$V-irix.patch
rm -f *.orig

# MIPSpro code is position independent by default: the same objects make
# the static and the shared library. n32 off_t is 64 bits already.
CFLAGS="-n32 -mips4 -O2 -diag_error 1035,1196"
gmake CC=c99 CFLAGS="$CFLAGS" LDFLAGS=-n32 RANLIB=true \
	libbz2.a bzip2 bzip2recover
c99 -n32 -mips4 -shared -soname libbz2.so.1.0 -o libbz2.so.$V \
	blocksort.o huffman.o crctable.o randtable.o compress.o \
	decompress.o bzlib.o
ln -s libbz2.so.$V libbz2.so.1.0

if [ -n "$CHECK" ]; then
	gmake test CC=c99 CFLAGS="$CFLAGS" LDFLAGS=-n32 RANLIB=true
	# the shared library against the static one
	c99 -n32 -mips4 -O2 -o bzip2-shared bzip2.c libbz2.so.$V \
		-rpath $W/bzip2-$V
	./bzip2-shared -9 < sample3.ref | ./bzip2 -d | cmp - sample3.ref
	./bzip2 -9 < sample3.ref | ./bzip2-shared -d | cmp - sample3.ref
	# the scripts, with this bzip2 first in PATH
	mkdir t
	cp sample1.ref t/a; cp sample2.ref t/b; cp sample1.ref t/c
	./bzip2 t/a t/b t/c
	PATH=`pwd`:$PATH ./bzdiff t/a.bz2 t/c.bz2
	if PATH=`pwd`:$PATH ./bzcmp t/a.bz2 t/b.bz2 > /dev/null; then
		echo "bzcmp: no difference found"; exit 1
	fi
	n=`PATH=\`pwd\`:$PATH ./bzgrep -c x t/a.bz2 t/b.bz2 | wc -l`
	test $n -eq 2
	echo "scripts: ok"
fi

rm -rf $S
mkdir -p $S$B/bin $S$B/lib32/pkgconfig $S$B/include \
	$S$B/share/man/man1 $S$B/src/brim_bzip2
cd $S$B
cp $W/bzip2-$V/bzip2 $W/bzip2-$V/bzip2recover bin/
/usr/bin/strip bin/bzip2 bin/bzip2recover
ln -s bzip2 bin/bunzip2
ln -s bzip2 bin/bzcat
cp $W/bzip2-$V/bzgrep $W/bzip2-$V/bzmore $W/bzip2-$V/bzdiff bin/
chmod 755 bin/bzgrep bin/bzmore bin/bzdiff
ln -s bzgrep bin/bzegrep
ln -s bzgrep bin/bzfgrep
ln -s bzdiff bin/bzcmp
# no bzless: IRIX has no less
cp $W/bzip2-$V/bzlib.h include/
cp $W/bzip2-$V/libbz2.a $W/bzip2-$V/libbz2.so.$V lib32/
ln -s libbz2.so.$V lib32/libbz2.so.1.0
ln -s libbz2.so.$V lib32/libbz2.so
sed "s/@V@/$V/" $K/bzip2.pc.in > lib32/pkgconfig/bzip2.pc
cd share/man/man1
cp $W/bzip2-$V/bzip2.1 $W/bzip2-$V/bzgrep.1 $W/bzip2-$V/bzmore.1 \
	$W/bzip2-$V/bzdiff.1 .
for m in bunzip2 bzcat bzip2recover; do echo ".so man1/bzip2.1" > $m.1; done
for m in bzegrep bzfgrep; do echo ".so man1/bzgrep.1" > $m.1; done
echo ".so man1/bzdiff.1" > bzcmp.1
cd $S$B
chmod 644 include/* lib32/libbz2.a lib32/pkgconfig/* share/man/man1/*
cp $D/dl/bzip2-$V.tar.gz $K/bzip2-$V-irix.patch src/brim_bzip2/
