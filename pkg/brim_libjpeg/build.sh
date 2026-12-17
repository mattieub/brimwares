#!/bin/sh
# build.sh: build the IJG JPEG library v10 for brim_libjpeg with MIPSpro,
# brim_bash and brim_gmake, and install it in stage/brim_libjpeg.
# CHECK=1 also runs the test suite in the build tree (build/libjpeg/
# check.log); the installed programs are checked the same way anyway.
set -e
V=10
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) write their
# temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libjpeg
S=$D/stage/brim_libjpeg
B=/usr/brimbelle
W=$D/build/libjpeg
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/jpegsrc.v$V.tar.gz | tar xf -
cd jpeg-$V

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (any program may load it with libpthread).
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# The default memory manager (jmemnobs.c: no temporary files).
CC="c99 -n32" CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196" \
bash ./configure --prefix=$B --libdir=$B/lib32 \
	--disable-dependency-tracking --enable-shared --enable-static
cat jconfig.h
gmake

if [ -n "$CHECK" ]; then
	if gmake check > $W/check.log 2>&1; then r=PASS; else r=FAIL; fi
	echo "$r: gmake check" | tee -a $W/check.log
fi

rm -rf $S
gmake install DESTDIR=$S
# cjpeg, djpeg and jpegtran link with libjpeg: libtool cannot relink
# programs against libraries in DESTDIR on IRIX, and may install its
# wrapper script. Link them by hand against the staged library, with
# /usr/brimbelle/lib32 as the only rpath (rdjpgcom and wrjpgcom do not
# use the library).
L="-L$S$B/lib32 -ljpeg -rpath $B/lib32"
F="-n32 -mips4 -TARG:proc=r12000 -O2"
for p in cjpeg djpeg jpegtran rdjpgcom wrjpgcom; do
	if sed 1q $S$B/bin/$p | egrep '^#!' > /dev/null; then
		echo "build.sh: $p: libtool wrapper, linked again"
		case $p in
		cjpeg) o="cjpeg.o rdppm.o rdgif.o rdtarga.o rdrle.o rdbmp.o rdswitch.o cdjpeg.o" ;;
		djpeg) o="djpeg.o wrppm.o wrgif.o wrtarga.o wrrle.o wrbmp.o rdcolmap.o cdjpeg.o" ;;
		jpegtran) o="jpegtran.o rdswitch.o cdjpeg.o transupp.o" ;;
		*) echo "build.sh: $p is a wrapper" >&2; exit 1 ;;
		esac
		c99 $F -o $S$B/bin/$p $o $L
	fi
done
cd $S$B
rm -f lib32/*.la
rm -rf share/doc
/usr/bin/strip bin/cjpeg bin/djpeg bin/jpegtran bin/rdjpgcom bin/wrjpgcom
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi

# the installed programs against the staged library: the checks of the
# test suite (gmake check), each output compared with the reference file
(
LD_LIBRARYN32_PATH=$S$B/lib32
export LD_LIBRARYN32_PATH
T=$W/jpeg-$V
O=$W/out
rm -rf $O
mkdir $O
bin/djpeg -dct int -ppm -outfile $O/testout.ppm $T/testorig.jpg
bin/djpeg -dct int -gif -outfile $O/testout.gif $T/testorig.jpg
bin/djpeg -dct int -bmp -colors 256 -outfile $O/testout.bmp $T/testorig.jpg
bin/cjpeg -dct int -outfile $O/testout.jpg $T/testimg.ppm
bin/djpeg -dct int -ppm -outfile $O/testoutp.ppm $T/testprog.jpg
bin/cjpeg -dct int -progressive -opt -outfile $O/testoutp.jpg $T/testimg.ppm
bin/jpegtran -outfile $O/testoutt.jpg $T/testprog.jpg
cmp $T/testimg.ppm $O/testout.ppm
cmp $T/testimg.gif $O/testout.gif
cmp $T/testimg.bmp $O/testout.bmp
cmp $T/testimg.jpg $O/testout.jpg
cmp $T/testimg.ppm $O/testoutp.ppm
cmp $T/testimgp.jpg $O/testoutp.jpg
cmp $T/testorig.jpg $O/testoutt.jpg
bin/wrjpgcom -comment brimbelle $T/testorig.jpg > $O/comment.jpg
bin/rdjpgcom $O/comment.jpg > $O/comment.txt
if egrep '^brimbelle$' $O/comment.txt > /dev/null; then :; else
	echo "build.sh: rdjpgcom:" >&2; cat $O/comment.txt >&2; exit 1
fi
echo "installed programs: all outputs identical to the references"
)	# no "|| exit 1": it would turn off set -e in the subshell
for f in bin/djpeg lib32/libjpeg.so.*.*; do
	echo "== $f"; elfdump -L $f | egrep 'SONAME|RPATH|NEEDED'
done
mkdir -p src/brim_libjpeg
cp $D/dl/jpegsrc.v$V.tar.gz src/brim_libjpeg/
