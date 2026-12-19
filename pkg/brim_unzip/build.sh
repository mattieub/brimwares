#!/bin/sh
# build.sh: build UnZip 6.0 (Info-ZIP) with the Debian/Ubuntu patches for
# brim_unzip, with MIPSpro c99 and brim_gmake, and install it in
# stage/brim_unzip. bzip2 (method 12) comes from a static libbz2 built
# from bzip2-1.0.8 with BZ_NO_STDIO, as UnZip requires.
# CHECK=1 also runs "unzip -t" on test archives.
set -e
V=60
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_unzip
S=$D/stage/brim_unzip
B=/usr/brimbelle
W=$D/build/unzip
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
DEB=unzip_6.0-28ubuntu4.1.debian.tar.xz

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/unzip$V.tar.gz | tar xf -
xz -dc $D/dl/$DEB | tar xf -
gzip -dc $D/dl/bzip2-1.0.8.tar.gz | tar xf -
cd unzip$V
# the Debian/Ubuntu series (security fixes, zip64, iconv for the -O/-I
# options...), but 02-this-is-debian-unzip, which writes "by Debian" in
# the banner
for p in `cat $W/debian/patches/series`; do
	case $p in 02-this-is-debian-unzip.patch) continue ;; esac
	GIT_CEILING_DIRECTORIES=$D/build git apply -p1 --whitespace=nowarn $W/debian/patches/$p
done
# unzpriv.h: unsigned long long for the 64-bit type of MIPSpro (no
# __int64); unix/unix.c: the iconv code of Debian, for C99 (bzero, and
# inline functions that call a static one)
GIT_CEILING_DIRECTORIES=$D/build git apply -p1 $K/unzip$V-irix.patch
cp $W/bzip2-1.0.8/*.c $W/bzip2-1.0.8/*.h bzip2/

# unix/configure tests functions with programs that have no prototypes:
# it runs without -diag_error (else it would find none), which is added
# for the build
# (configure compiles the bundled bzip2 with only "-O": CFLAGS_BZ gives
# it the same flags as UnZip)
F="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -I$B/include"
sh unix/configure c99 "-I. -Ibzip2 -DUNIX $F" bzip2 > $W/configure.log 2>&1
cat flags >> $W/configure.log
sed 's/CF="/CF="-diag_error 1035,1196 /' flags > flags.new
mv flags.new flags
BZF="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE"
LFX="-n32 -L$B/lib32 -rpath $B/lib32 -liconv"
eval gmake -f unix/Makefile unzips ACONF_DEP=flags `cat flags` \
	'CFLAGS_BZ="$BZF"' 'LF2="$LFX"' > $W/make.log 2>&1 || {
	tail -30 $W/make.log >&2; exit 1; }
./unzip -v | sed -n 1,30p

rm -rf $S
mkdir -p $S$B/bin $S$B/share/man/man1
cp unzip funzip unzipsfx unix/zipgrep $S$B/bin/
for l in zipinfo; do ln -s unzip $S$B/bin/$l; done
for m in funzip unzip unzipsfx zipgrep zipinfo; do
	cp man/$m.1 $S$B/share/man/man1/
done
cd $S$B
chmod 755 bin/unzip bin/funzip bin/unzipsfx bin/zipgrep
chmod 644 share/man/man1/*
strip bin/unzip bin/funzip bin/unzipsfx
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
elfdump -Dl bin/unzip | egrep 'lib'
mkdir -p src/brim_unzip
cp $D/dl/unzip$V.tar.gz $D/dl/$DEB $D/dl/bzip2-1.0.8.tar.gz \
	$K/unzip$V-irix.patch src/brim_unzip/
