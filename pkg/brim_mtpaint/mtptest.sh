#!/bin/sh
# mtptest.sh [MTPAINT]: the file formats of mtPaint (brim_mtpaint),
# checked against the ImageVision tools of IRIX (imgcopy), whose readers
# and writers owe nothing to mtPaint or to the brimbelle libraries: for
# PNG, JPEG, TIFF, BMP and PPM, and for GIF and XPM with an image of 64
# colours, an image written by mtPaint is read by imgcopy, and an image
# written by imgcopy is read by mtPaint; TGA, PCX, PAM and mtPaint's own
# PMM go through mtPaint both ways. The test images (imgcmp.pl) are of
# 61 x 37 pixels: odd sizes, for the padding of the rows. With DISPLAY,
# mtPaint shows an image of 256 x 160 pixels in its window, and the image
# must be found in a shot of the window (scrsave), pixel for pixel.
# Runs in build/mtpaint/test, with a home of its own (~/.mtpaint).
# MTPAINT: the program (default: the staged one).
# No set -e: the sh of IRIX would quit on the first comparison that fails
# inside backquotes, even in an if; each failure is counted (fail).
D=${BRIM:-$HOME/brimbelle}
K=$D/pkg/brim_mtpaint
M=${1:-$D/stage/brim_mtpaint/usr/brimbelle/bin/mtpaint}
T=$D/build/mtpaint/test
rm -rf $T
mkdir -p $T/home
cd $T || exit 1
HOME=$T/home
export HOME
fail=0

# mt SCRIPT...: mtPaint in command-line mode; any message but its
# progress ("Saving PNG image - Please Wait ...", a line of stars) is an
# error
mt() {
	$M --cmd "$@" > mt.log 2>&1
	r=$?
	egrep -v '^(Saving|Loading) .* - Please Wait \.\.\.$|^\*+$' mt.log > mt.err
	if [ $r = 0 ] && [ ! -s mt.err ]; then :; else
		echo "mtpaint --cmd $*: exit status $r"; cat mt.err; fail=1
	fi
}
# ifl IN OUT FORMAT [OPTIONS]: imgcopy
ifl() {
	if /usr/sbin/imgcopy -f$3 $4 $1 $2 > ifl.log 2>&1; then :; else
		echo "imgcopy -f$3 $4 $1 $2:"; cat ifl.log; fail=1
	fi
}
# check NAME A.ppm B.ppm [MAX [MEAN]]
check() {
	if [ ! -f $2 ] || [ ! -f $3 ]; then
		echo "$1: $2 or $3 missing: FAILED"; fail=1; return
	fi
	if r=`perl $K/imgcmp.pl cmp $2 $3 $4 $5`; then echo "$1: $r"; else
		echo "$1: $r: FAILED"; fail=1
	fi
}

perl $K/imgcmp.pl gen 61 37 rgb.ppm
perl $K/imgcmp.pl gen64 61 37 pal.ppm

# RGB: written by mtPaint, read by imgcopy and by mtPaint
mt -file/open=rgb.ppm -file/as=m.png format=png -file/as=m.jpg format=jpeg \
	-file/as=m.tif format=tiff -file/as=m.bmp format=bmp -file/as=m.tga format=tga \
	-file/as=m.pcx format=pcx -file/as=m.pam format=pam -file/as=m.pmm format=pmm \
	-file/as=m.ppm format=ppm
for x in png jpg tif bmp ppm; do
	ifl m.$x i-m.$x.ppm PPM
done
for x in png jpg tif bmp tga pcx pam pmm ppm; do
	mt -file/open=m.$x -file/as=m-m.$x.ppm format=ppm
done
for x in png tif bmp ppm; do
	check "mtPaint $x, read by imgcopy" rgb.ppm i-m.$x.ppm
done
for x in png tif bmp tga pcx pam pmm ppm; do
	check "mtPaint $x, read by mtPaint" rgb.ppm m-m.$x.ppm
done
# JPEG: lossy (quality 85 of mtPaint): the decoded image is compared by
# its mean difference. The two decoders (libjpeg 10 of brimbelle, the
# older libjpeg of the ImageVision Library) differ at the edges of the
# colours (libjpeg 9 and later scale the chroma up otherwise): by their
# mean difference too
check "mtPaint jpg, read by imgcopy" rgb.ppm i-m.jpg.ppm 255 12
check "mtPaint jpg, read by mtPaint" rgb.ppm m-m.jpg.ppm 255 12
check "mtPaint jpg, the two readers" i-m.jpg.ppm m-m.jpg.ppm 255 3

# RGB: written by imgcopy, read by mtPaint
for f in PNG:png JFIF:jpg TIFF:tif BMP:bmp PPM:ppm; do
	x=`echo $f | sed 's/.*://'`
	ifl rgb.ppm i.$x `echo $f | sed 's/:.*//'`
	mt -file/open=i.$x -file/as=m-i.$x.ppm format=ppm
done
for x in png tif bmp ppm; do
	check "imgcopy $x, read by mtPaint" rgb.ppm m-i.$x.ppm
done
ifl i.jpg i-i.jpg.ppm PPM
check "imgcopy jpg, the two readers" i-i.jpg.ppm m-i.jpg.ppm 255 3

# 64 colours: GIF and XPM, from an indexed image (exact conversion)
mt -file/open=pal.ppm -image/indexed palette=exact -file/as=m.gif format=gif \
	-file/as=m.xpm format=xpm -file/as=m-pal.png format=png
for x in gif xpm; do
	ifl m.$x i-m.$x.ppm PPM
	mt -file/open=m.$x "-image/convert to rgb" -file/as=m-m.$x.ppm format=ppm
	check "mtPaint $x, read by imgcopy" pal.ppm i-m.$x.ppm
	check "mtPaint $x, read by mtPaint" pal.ppm m-m.$x.ppm
done
ifl m-pal.png i-m-pal.png.ppm PPM
check "mtPaint indexed png, read by imgcopy" pal.ppm i-m-pal.png.ppm
# (the GIF writer of imgcopy moves the colours by up to 4, 85 becoming 84
# or 86: the GIF is compared as imgcopy reads it back)
ifl pal.ppm i.gif GIF
ifl i.gif i-i.gif.ppm PPM
mt -file/open=i.gif "-image/convert to rgb" -file/as=m-i.gif.ppm format=ppm
check "imgcopy gif, read by mtPaint and by imgcopy" i-i.gif.ppm m-i.gif.ppm

# SVG: imported through gdk-pixbuf and the SVG loader of brim_librsvg
f=/usr/brimbelle/share/icons/hicolor/scalable/apps/gnome-mplayer.svg
if [ -f $f ]; then
	mt -file/open=$f -file/as=svg.ppm format=ppm
	if [ -s svg.ppm ]; then echo "svg (gnome-mplayer.svg): `perl $K/imgcmp.pl size svg.ppm`"; else
		echo "svg: no image: FAILED"; fail=1
	fi
fi

# the window: the image at 100 %, found in a shot of the window
if [ -n "$DISPLAY" ]; then
	perl $K/imgcmp.pl gen 256 160 win.ppm
	mt -file/open=win.ppm -file/as=win.png format=png
	$M win.png > gui.log 2>&1 &
	pid=$!
	sleep 25
	# the toplevel of mtPaint: WxH+X+Y on the screen
	g=`/usr/bin/X11/xwininfo -root -tree | perl -ne 'if (/"mtPaint[^"]*win\.png[^"]*":.*\s(\d+)x(\d+)[-+]\d+[-+]\d+\s+\+(-?\d+)\+(-?\d+)/) { print "$1 $2 $3 $4\n"; exit }'`
	if [ -z "$g" ]; then
		echo "window: not found"; fail=1
	else
		set -- $g
		sh=`/usr/bin/X11/xwininfo -root | perl -ne 'print $1 if /Height: (\d+)/'`
		echo "window: $1 x $2 at $3,$4"
		/usr/sbin/scrsave win.rgb $3 `expr $3 + $1 - 1` `expr $sh - $4 - $2` `expr $sh - $4 - 1` > /dev/null 2>&1
		ifl win.rgb shot.ppm PPM
		ifl win.rgb shot.png PNG
		if r=`perl $K/imgcmp.pl find shot.ppm win.ppm`; then echo "window: the image $r"; else
			echo "window: the image $r: FAILED"; fail=1
		fi
	fi
	kill $pid 2>/dev/null || true
	sleep 2
	if kill -0 $pid 2>/dev/null; then kill -9 $pid; fi
	if [ -s gui.log ]; then echo "window: messages:"; sort gui.log | uniq -c | sort -rn | sed 10q | cut -c1-200; fi
	if [ -f core ]; then echo "window: core"; fail=1; fi
fi
if [ -f core ]; then echo "core"; fail=1; fi

if [ $fail = 0 ]; then echo "mtptest.sh: all passed"; else echo "mtptest.sh: FAILED"; exit 1; fi
