#!/bin/sh
# build.sh: build Little CMS 2.20 for brim_lcms2 with MIPSpro, brim_bash
# and brim_gmake, the utilities against brim_libjpeg and brim_libtiff,
# and install it in stage/brim_lcms2.
# CHECK=1 also runs the test suite (results in build/lcms2/check.log).
set -e
V=2.20
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) and the tests write their temporary
# files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_lcms2
S=$D/stage/brim_lcms2
B=/usr/brimbelle
W=$D/build/lcms2
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
F="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196"
# brim_libtiff from its stage when it is not installed yet (for tificc)
OVERLAY=brim_libtiff
. $D/tools/overlay.sh

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/lcms2-$V.tar.gz | tar xf -
cd lcms2-$V
if [ -f $K/lcms2-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/lcms2-$V-irix.patch
	find . -name "*.orig" -print | xargs rm -f
fi

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (any program may load it with libpthread).
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# -OPT:IEEE_NaN_inf=ON: comparisons with NaN and infinity as IEEE 754
#   says (MIPSpro does not by default): the floating-point pipelines of
#   lcms2 test for them, and a profile may hold any value.
# -Wl,-rpath: libtool takes a bare -rpath for its own option; the
#   utilities need the RPATH /usr/brimbelle/lib32 for libjpeg and libtiff.
# The fast_float and threaded plugins are not built (--with-fastfloat,
#   --with-threaded: GPL 3, "use only if GPL", and nothing asks for them).
# -DCMS_PTR_ALIGNMENT=8: the sub-allocator of the contexts (cmserr.c)
#   aligns its blocks to sizeof(void *), 4 in n32, and puts doubles in
#   them: the test suite died of SIGBUS (an ldc1 at an address 4 mod 8,
#   in cmsSetAdaptationStateTHR). lcms2_internal.h lets the build set the
#   alignment, for the same reason on SPARC.
# libtiff from the overlay when it is not installed yet: its headers
#   and library first in the search paths.
case " $OVUSED " in *" brim_libtiff "*) I="-I$OV/include -I$B/include"; L="-L$OV/lib32 -L$B/lib32" ;;
	*) I="-I$B/include"; L="-L$B/lib32" ;; esac
I="$I -DCMS_PTR_ALIGNMENT=8"
CC="c99 -n32" CFLAGS="$F" CPPFLAGS="$I" CXX=CC \
LDFLAGS="$L -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 \
	--disable-dependency-tracking --enable-shared --enable-static \
	> $W/configure.out 2>&1 || { tail -30 $W/configure.out >&2; exit 1; }
egrep '^(LCMS_LIB_DEPLIBS|JPEGICC_DEPLIBS|TIFFICC_DEPLIBS|CFLAGS|CC) =' Makefile
egrep '^#define (CMS_|HAVE_)' config.h 2>/dev/null || true
for v in JPEGICC TIFFICC; do
	egrep "^${v}_DEPLIBS = .*-l(jpeg|tiff)" Makefile > /dev/null ||
		{ echo "build.sh: $v without its library" >&2; exit 1; }
done
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`"
egrep 'cc-[0-9]+ c99: WARNING' $W/make.log | sed 's/.*\(cc-[0-9]*\).*/\1/' | sort | uniq -c || true

if [ -n "$CHECK" ]; then
	if gmake check > $W/check.log 2>&1; then r=PASS; else r=FAIL; fi
	echo "$r: gmake check" | tee -a $W/check.log
	egrep -i 'fail|error|ok$|passed|speed' $W/check.log | sort | uniq -c | sort -rn | sed 30q || true
fi

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -30 $W/install.log >&2; exit 1; }
cd $S$B
# libtool cannot relink programs against libraries in DESTDIR on IRIX
# (inherit_rpath): it installed its wrapper scripts. Each wrapper holds
# the relink command, with /usr/brimbelle/lib32 as the only run path; run
# it against the staged library (as brim_flac does).
for f in bin/*; do
	grep "temporary wrapper script for" $f > /dev/null || continue
	relink_command=
	eval "`sed -n '/^relink_command=/p' $f`"
	if [ -z "$relink_command" ]; then echo "build.sh: $f: no relink command" >&2; exit 1; fi
	relink_command=`echo "$relink_command" | sed "s|@OUTPUT@|$S$B/$f.new|; s| -L$B/lib32 | -L$S$B/lib32 -L$B/lib32 |"`
	eval "$relink_command" > /dev/null
	mv $f.new $f
	chmod 755 $f
	echo "build.sh: $f linked again"
done
rm -f lib32/*.la
rm -rf share/doc
chmod 755 lib32/lib*.so.*
for f in bin/*; do
	case "`file $f`" in *ELF*) /usr/bin/strip $f ;; esac
done
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
echo "programs: `ls bin | tr '\n' ' '`"

# the staged programs and library: transicc converts colours between the
# built-in sRGB and Lab profiles (the red of sRGB is L* 54.3, a* 80.8,
# b* 69.9 in Lab D50), linkicc writes a device link sRGB -> Lab that
# transicc uses, psicc writes the PostScript of the sRGB profile, tificc
# converts an RGB TIFF to Lab and jpgicc a JPEG file
(
# rld searches the RPATH (/usr/brimbelle/lib32) before
# LD_LIBRARYN32_PATH: the stage (and the overlay) go first in the root
# path of rld instead, or an installed library would be the one tested
_RLDN32_ROOT=$S:$D/build/overlay:/
export _RLDN32_ROOT
cd $W
P=$S$B/bin
echo "255 0 0" | $P/transicc -n -i'*sRGB' -o'*Lab' > red.txt
cat red.txt
perl -ane 'exit !(abs ($F[0] - 54.29) < 0.05 && abs ($F[1] - 80.80) < 0.1 && abs ($F[2] - 69.89) < 0.1)' red.txt ||
	{ echo "build.sh: transicc: red is not L* 54.29 a* 80.80 b* 69.89" >&2; exit 1; }
$P/linkicc -o link.icc '*sRGB' '*Lab'
echo "255 0 0" | $P/transicc -n -llink.icc > red2.txt
cat red2.txt
perl -ane 'exit !(abs ($F[0] - 54.29) < 0.2 && abs ($F[1] - 80.80) < 0.3 && abs ($F[2] - 69.89) < 0.3)' red2.txt ||
	{ echo "build.sh: transicc through the device link" >&2; exit 1; }
$P/psicc -i'*sRGB' > srgb.ps
egrep -c 'CIEBased|setcolorspace|/RangeABC' srgb.ps > /dev/null ||
	{ echo "build.sh: psicc wrote no colour space" >&2; exit 1; }
echo "psicc: `ls -l srgb.ps | awk '{ print $5 }'` bytes of PostScript"
perl -e '
	$w = 64; $h = 48;
	open F, ">t.ppm" or die; binmode F;
	print F "P6\n$w $h\n255\n";
	for $y (0 .. $h - 1) { for $x (0 .. $w - 1) {
		print F pack ("C3", $x * 4, $y * 5, 128); } }
	close F;'
# the tools of libtiff: those of the overlay when it is not installed
case " $OVUSED " in *" brim_libtiff "*) TB=$OV/bin ;; *) TB=$B/bin ;; esac
$TB/ppm2tiff -c none t.ppm t.tif
$P/tificc -i'*sRGB' -o'*Lab' t.tif lab.tif
$TB/tiffinfo lab.tif | egrep 'Photometric'
$TB/tiffinfo lab.tif | egrep 'CIE L\*a\*b\*' > /dev/null ||
	{ echo "build.sh: tificc did not write Lab" >&2; exit 1; }
$B/bin/cjpeg -quality 90 t.ppm > t.jpg
$P/jpgicc -i'*sRGB' -o'*Lab' t.jpg lab.jpg
$B/bin/djpeg lab.jpg > /dev/null ||
	{ echo "build.sh: jpgicc wrote no JPEG file" >&2; exit 1; }
echo "tificc and jpgicc: sRGB to Lab, `ls -l lab.tif | awk '{ print $5 }'` and `ls -l lab.jpg | awk '{ print $5 }'` bytes"
)	# no "|| exit 1": it would turn off set -e in the subshell
for f in bin/transicc bin/tificc bin/jpgicc lib32/liblcms2.so.*.*; do
	echo "== $f"; elfdump -L $f | egrep 'SONAME|RPATH|NEEDED'
	if elfdump -L $f | egrep "RPATH.*($D|build/|stage/)" > /dev/null; then
		echo "build.sh: $f: RPATH into the build tree" >&2; exit 1
	fi
	if elfdump -L $f | egrep "RPATH.*$B/lib32" > /dev/null; then :; else
		echo "build.sh: $f: no RPATH $B/lib32" >&2; exit 1
	fi
done
if egrep "$OV" lib32/pkgconfig/*.pc; then
	echo "build.sh: overlay path in the pkg-config files" >&2; exit 1
fi
mkdir -p src/brim_lcms2
cp $D/dl/lcms2-$V.tar.gz src/brim_lcms2/
if [ -f $K/lcms2-$V-irix.patch ]; then cp $K/lcms2-$V-irix.patch src/brim_lcms2/; fi
