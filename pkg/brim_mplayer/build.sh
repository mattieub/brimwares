#!/bin/sh
# build.sh: build MPlayer 1.5 (with its FFmpeg) for brim_mplayer with gcc
# 4.7.4 (brim_gcc), brim_bash and brim_gmake, check its decoders against
# the checksums of the FFmpeg test suite, and install it in
# stage/brim_mplayer.
# gcc, not MIPSpro: MIPSpro 7.4 compiles wrong the C99 designated
# initializers of arrays of structures with holes, which FFmpeg has
# everywhere (tools/mipspro/README).
# CHECK=1: also the decoding speed of the samples (-benchmark).
set -e
V=1.5
D=${BRIM:-$HOME/brimbelle}
# the compilers (gcc: /var/tmp/cc*) write their temporary files in
# TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_mplayer
S=$D/stage/brim_mplayer
B=/usr/brimbelle
W=$D/build/mplayer
G=$B/gcc-4.7/bin
# the tools of brim_gcc first: GNU nm (nm -P, for the check of the symbol
# prefix in configure), ar and strings
PATH=$G:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
PKG_CONFIG_PATH=$B/lib32/pkgconfig
export PATH PKG_CONFIG_PATH
# the sh of IRIX (ksh) does $( ), $(( )) and ~ only with _XPG=1 (sh(1),
# COMPATIBILITY ISSUES), and version.sh, ffbuild/version.sh and
# ffbuild/libversion.sh use $( ): without it, the version strings are
# the text of the commands. No echo -n in the build (_XPG=1 prints it).
_XPG=1
# the version of FFmpeg is that of its RELEASE file, not the last commit
# of a git repository above the build directory
GIT_CEILING_DIRECTORIES=$D/build
export _XPG GIT_CEILING_DIRECTORIES

rm -rf $W
mkdir -p $W/bin
cd $W
# the install of IRIX does not have the syntax of GNU install (-d, -m):
# install-sh of automake, taken from the m4 source
gzip -dc $D/dl/m4-1.4.21.tar.gz | tar xf - m4-1.4.21/build-aux/install-sh
mv m4-1.4.21/build-aux/install-sh bin/install-sh
rm -rf m4-1.4.21
chmod 755 bin/install-sh
xz -dc $D/dl/MPlayer-$V.tar.xz | tar xf -
cd MPlayer-$V
/usr/sbin/patch -p1 -s < $K/MPlayer-$V-irix.patch
find . -name '*.orig' -print | xargs rm -f

# configure picks the optimization itself: -O4 (-O3 for gcc) -ffast-math
# -fomit-frame-pointer, and -mips4 -mtune=r12000 from hinv (the patch);
# -mips4 runs on any MIPS IV system.
# -D_SGI_MP_SOURCE: errno is (*__oserror()); mplayer has threads
#   (tools/errnocheck.sh).
# --enable-big-endian: configure would find the byte order with the
#   strings of a test program.
# --enable-png: configure does not look for libpng on IRIX (which had an
#   old one of its own); that of brim_libpng.
# freetype and fontconfig are left to the detection: --enable-fontconfig
# would skip it, and with it -lfontconfig (config.h is checked below).
# No SDL (X11, OpenGL and the Audio Library of IRIX are direct), no GUI
# (GTK), no GnuTLS nor OpenSSL (OpenSSL is off by default: not GPL
# compatible): no https.
bash ./configure --prefix=$B --mandir=$B/share/man \
	--confdir=$B/etc/mplayer --datadir=$B/share/mplayer \
	--cc=$G/gcc --host-cc=$G/gcc --ar=$G/ar --with-install=$W/bin/install-sh \
	--extra-cflags="-mabi=n32 -D_SGI_MP_SOURCE -I$B/include" \
	--extra-ldflags="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
	--language=en --enable-big-endian --enable-png \
	--disable-sdl --disable-gui --disable-gnutls --disable-smb --disable-lirc --disable-lircc \
	--enable-ass-internal \
	> $W/configure.out 2>&1 || { tail -30 $W/configure.out >&2; exit 1; }
sed -n '/^Config files successfully generated/,$p' $W/configure.out
for d in 'HAVE_BIGENDIAN 1' 'HAVE_FAST_64BIT 1' 'HAVE_FAST_CLZ 0' \
	'CONFIG_SGI_AUDIO 1' 'CONFIG_GL 1' 'CONFIG_X11 1' 'CONFIG_FREETYPE 1' \
	'CONFIG_FONTCONFIG 1' 'CONFIG_ASS 1' 'CONFIG_PNG 1' 'CONFIG_JPEG 1' \
	'CONFIG_ICONV 1' 'HAVE_PTHREADS 1' 'CONFIG_ZLIB 1' 'CONFIG_BZLIB 1'; do
	if egrep "^#define $d\$" config.h > /dev/null; then :; else
		echo "build.sh: config.h: no #define $d" >&2; exit 1
	fi
done
if egrep 'mtune=r12000' config.mak > /dev/null; then :; else
	echo "build.sh: config.mak: no -mtune=r12000" >&2; exit 1
fi

gmake > $W/make.log 2>&1 || { tail -40 $W/make.log >&2; exit 1; }
egrep -c 'warning:' $W/make.log | sed 's/^/build.sh: warnings: /'

# the decoders, against the checksums of each frame of the FFmpeg test
# suite (tests/ref/fate): the samples are in $D/dl/fate (see the
# relnotes); h264 (CAVLC, CABAC, high profile), VP8, MPEG-2, MS MPEG-4
# v1, VP3, Sorenson 3. -nosound -vo yuv4mpeg: each decoded frame, as is.
# VP3 with -noslices: with slices, the frames of mplayer are not those
# of FFmpeg (the other decoders give the same frames with slices).
F=$D/dl/fate
R=ffmpeg/tests/ref/fate
fail=0
for t in "h264-conformance_BA1_Sony_D.jsv h264-conformance-ba1_sony_d -demuxer lavf -vc ffh264" \
	"h264-conformance_CABA1_SVA_B.264 h264-conformance-caba1_sva_b -demuxer lavf -vc ffh264" \
	"h264-conformance_FRext_FRExt1_Panasonic.avc h264-conformance-frext-frext1_panasonic_c -demuxer lavf -vc ffh264" \
	"vp8-test-vectors-r1_vp80-00-comprehensive-001.ivf vp8-test-vector-001 -vc ffvp8" \
	"mpeg2_t.mpg mpeg2-ticket186 -vc ffmpeg2 -lavdopts idct=2:bitexact" \
	"msmpeg4v1_mpg4.avi msmpeg4v1 -vc ffmp41 -lavdopts idct=2:bitexact" \
	"vp3_vp31.avi vp31 -vc ffvp3 -lavdopts bitexact -noslices" \
	"svq3_Vertical400kbit.sorenson3.mov svq3-1 -vc ffsvq3"; do
	set -- $t
	f=$1; r=$2; shift 2
	# mpeg2/t.mpg: mplayer shows first a frame that FFmpeg drops, and at
	# the end of this cut file one frame of its own in place of the last
	# two of FFmpeg: the 349 frames between are compared
	c=
	case $r in
	mpeg2-ticket186) c="-skip 1 -count 349";;
	esac
	rm -f $W/out.y4m
	./mplayer -really-quiet -noconfig all -nosound -noframedrop -nocorrect-pts \
		-vo yuv4mpeg:file=$W/out.y4m "$@" $F/$f > $W/fate-$r.out 2>&1 || true
	if res=`perl $K/fatecheck.pl $c $W/out.y4m $R/$r`; then
		echo "build.sh: fate $r: $res"
	else
		echo "build.sh: fate $r: FAILED $res" >&2
		tail -5 $W/fate-$r.out >&2
		fail=1
	fi
done
rm -f $W/out.y4m
[ $fail = 0 ] || exit 1
if [ -n "$CHECK" ]; then
	for f in $F/*; do
		./mplayer -noconfig all -benchmark -nosound -vo null $f 2>&1 |
			egrep '^BENCHMARKs' | sed "s|^|build.sh: `basename $f`: |"
	done
fi

rm -rf $S
gmake install DESTDIR=$S INSTALLSTRIP= > $W/install.log 2>&1 ||
	{ tail -20 $W/install.log >&2; exit 1; }
# the icon of the IRIX desktop (mplayer.ftr, mplayer.fti of mkfti.pl) and
# its links in the Icon Catalog (Applications and MediaTools pages),
# relative as the others there (a link takes its type from its own name:
# glob("MPlayer"))
mkdir -p $S/usr/lib/filetype/install/iconlib
cp $K/mplayer.ftr $S/usr/lib/filetype/install/mplayer.ftr
cp $K/mplayer.fti $S/usr/lib/filetype/install/iconlib/mplayer.fti
chmod 644 $S/usr/lib/filetype/install/mplayer.ftr $S/usr/lib/filetype/install/iconlib/mplayer.fti
for p in Applications MediaTools; do
	mkdir -p $S/usr/lib/desktop/iconcatalog/pages/C/$p
	ln -s ../../../../../../brimbelle/bin/mplayer \
		$S/usr/lib/desktop/iconcatalog/pages/C/$p/MPlayer
done
# the rule compiled as /usr/lib/filetype would, with the icons it includes
T=$W/ftr
rm -rf $T
mkdir -p $T/install/iconlib $T/iconlib
cp /usr/lib/filetype/iconlib/generic.exec.open.fti /usr/lib/filetype/iconlib/generic.exec.closed.fti $T/iconlib/
cp $K/mplayer.ftr $T/install/
cp $K/mplayer.fti $T/install/iconlib/
if (cd $T/install && /usr/sbin/fftr mplayer.ftr -o ../mplayer.otr) > $W/fftr.out 2>&1; then :; else
	echo "build.sh: fftr:" >&2; cat $W/fftr.out >&2; exit 1
fi
if [ -s $W/fftr.out ]; then
	echo "build.sh: fftr:" >&2; cat $W/fftr.out >&2; exit 1
fi

cd $S$B
/usr/bin/strip bin/mplayer bin/mencoder
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for p in mplayer mencoder; do
	elfdump -L bin/$p | egrep 'NEEDED|RPATH' > $W/elf.out
	cat $W/elf.out
	if egrep 'RPATH' $W/elf.out | egrep -v 'RPATH +/usr/brimbelle/lib32$' > /dev/null; then
		echo "build.sh: $p: wrong RPATH" >&2; exit 1
	fi
done
mkdir -p src/brim_mplayer
cp $D/dl/MPlayer-$V.tar.xz $K/MPlayer-$V-irix.patch $K/fatecheck.pl $K/mkfti.pl src/brim_mplayer/
