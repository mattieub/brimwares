#!/bin/sh
# build.sh: build GNU libiconv 1.19.1 for brim_libiconv with MIPSpro,
# brim_bash and brim_gmake, and install it in stage/brim_libiconv.
# CHECK=1 also runs the test suite (results in build/libiconv/check.log).
set -e
V=1.19.1
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libiconv
S=$D/stage/brim_libiconv
B=/usr/brimbelle
W=$D/build/libiconv
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/libiconv-$V.tar.gz | tar xf -
cd libiconv-$V
# gnulib: getprogname with /proc/pinfo, as gnulib had before it dropped
# IRIX (Mattieu's patch returned "iconv"); ckd_add without "(bool)",
# whose "!" MIPSpro drops (srclib/malloca.c)
patch -p1 -s < $K/libiconv-$V-irix.patch
find . -name '*.orig' -print | xargs rm -f

# cc-3970 (pointer converted to an integer of the same size) is harmless
# in n32.
# _SGI_MP_SOURCE: the library sets errno (E2BIG, EILSEQ, EINVAL) through
# (*__oserror()). In a program linked with libpthread, that is the errno
# of the thread, which the program reads when it is built with
# _SGI_MP_SOURCE (gcc -pthread of brimbelle, git); the global errno would
# leave it stale (git saw no E2BIG and failed every conversion that
# grows the text). Without libpthread, __oserror() returns &errno.
CC=c99 CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196 -woff 3970" \
LDFLAGS=-n32 bash ./configure --prefix=$B --libdir=$B/lib32 \
	--disable-dependency-tracking --disable-nls --enable-shared --enable-static
gmake

if [ -n "$CHECK" ]; then
	if gmake check > $W/check.log 2>&1; then r=PASS; else r=FAIL; fi
	echo "$r: gmake check" | tee -a $W/check.log
fi

rm -rf $S
gmake install DESTDIR=$S
# src/Makefile links iconv at install time against the library in
# DESTDIR, with DESTDIR in its rpath: link it again, with
# /usr/brimbelle/lib32 as the only rpath
(cd src && c99 -n32 -mips4 -TARG:proc=r12000 -O2 -o $S$B/bin/iconv iconv.o \
	../srclib/libicrt.a -L$S$B/lib32 -liconv -rpath $B/lib32)
cd $S$B
rm -f lib32/*.la
rm -rf share/doc
strip bin/iconv
# the libraries set errno through (*__oserror()) only (_SGI_MP_SOURCE)
for l in lib32/libiconv.so.3 lib32/libcharset.so.2; do
	s=`elfdump -Dt $l | egrep " (errno|__oserror)$" | sed 's/.* //' | sort -u | tr "\n" " "`
	case "$s" in
	""|"__oserror ") ;;
	*) echo "build.sh: $l uses the global errno ($s)" >&2; exit 1 ;;
	esac
done
# GNU tools: the plain name and a g name
ln -s iconv bin/giconv
mkdir -p src/brim_libiconv
cp $D/dl/libiconv-$V.tar.gz $K/libiconv-$V-irix.patch src/brim_libiconv/
