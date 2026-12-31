#!/bin/sh
# mutest.sh [BINDIR]: check MuPDF (brim_mupdf), installed or the
# programs of BINDIR (a stage):
# - a PDF made by mutool create (text in the standard fonts, accents,
#   a filled shape) drawn to PNG by mutool draw and muraster, and its
#   text extracted (mutool draw -F txt);
# - mutool info, clean (decompressed, then compressed again) and the
#   same text again;
# - the page converted to gray and to CMYK (lcms2mt);
# - an HTML page (the HTML engine and HarfBuzz) and an SVG icon of
#   Adwaita drawn;
# - on $DISPLAY: the viewer with the PDF, a shot of it (shot.png), no
#   core file.
# The results go to build/mupdf/t (or $TMPDIR/mutest). Part of
# brim_mupdf.
P=${1:-/usr/brimbelle/bin}
D=${BRIM:-$HOME/brimbelle}
if [ -d $D/build/mupdf ]; then T=$D/build/mupdf/t; else T=${TMPDIR:-$HOME}/mutest; fi
rm -rf $T
mkdir -p $T
cd $T
fail=0
run () { perl -e 'alarm 300; exec @ARGV' "$@" > $T/run.out 2>&1 || { echo "$*: failed"; sed 10q $T/run.out; fail=1; }; }

$P/mutool -v 2>&1 | sed 1q
# the page: a title in Helvetica-Bold, a line in Times-Roman with
# accents (WinAnsi), a red rectangle
cat > page.txt <<'EOF'
%%MediaBox 0 0 400 200
%%Font H Helvetica-Bold
%%Font T Times-Roman
1 0 0 rg 20 20 100 50 re f
BT /H 24 Tf 20 150 Td (Brimbelle sur IRIX) Tj ET
BT /T 14 Tf 20 110 Td (Un \351t\351 \340 la fen\352tre du ch\342teau) Tj ET
EOF
run $P/mutool create -o t.pdf page.txt
run $P/mutool info t.pdf
egrep -i 'pages|fonts' run.out | sed 4q
run $P/mutool draw -q -r 72 -o t.png t.pdf
run $P/mutool draw -q -F txt -o t.txt t.pdf
if egrep 'Brimbelle sur IRIX' t.txt > /dev/null && egrep 'Un été à la fenêtre du château' t.txt > /dev/null; then
	echo "t.pdf: text found"
else
	echo "t.pdf: text not found"; cat t.txt; fail=1
fi
# the red rectangle at 72 dpi: from 20,130 to 120,180 (y down), in the
# PNG; muraster (ppm) the same page
run $P/muraster -r 72 -o t.ppm t.pdf
for f in t.png t.ppm; do
	if [ -s $f ]; then echo "$f: `ls -l $f | awk '{print $5}'` bytes"; else echo "$f: not written"; fail=1; fi
done
if perl -e 'open F, shift or exit 1; binmode F; local $/; $_ = <F>;
	s/^P6\s+(\d+)\s+(\d+)\s+255\s// or exit 1; my ($w, $h) = ($1, $2);
	my $o = (150 * $w + 70) * 3; my @p = unpack "C3", substr($_, $o, 3);
	print "t.ppm: ${w}x$h, pixel (70,150) @p\n"; exit(($p[0] > 200 && $p[1] < 50 && $p[2] < 50) ? 0 : 1)' t.ppm; then
	:
else
	echo "t.ppm: the rectangle is not red"; fail=1
fi
# muraster draws as mutool draw does: by default (3 threads), and in
# seven bands of 32 rows (-B 32 -M 1) without threads (-T 0), in two
# threads (each one given several bands) and in seven
run $P/mutool draw -q -r 72 -o d.ppm t.pdf
run $P/muraster -r 72 -B 32 -M 1 -T 0 -o b0.ppm t.pdf
run $P/muraster -r 72 -B 32 -M 1 -T 2 -o b2.ppm t.pdf
run $P/muraster -r 72 -B 32 -M 1 -T 7 -o b7.ppm t.pdf
for f in t.ppm b0.ppm b2.ppm b7.ppm; do
	if cmp -s $f d.ppm; then echo "$f: the same as mutool draw"; else echo "$f: differs from mutool draw"; fail=1; fi
done
run $P/mutool clean -d t.pdf td.pdf
run $P/mutool clean -z td.pdf tz.pdf
run $P/mutool draw -q -F txt -o tz.txt tz.pdf
if cmp -s t.txt tz.txt; then echo "clean -d, -z: same text"; else echo "clean: text differs"; fail=1; fi
# the colour management (lcms2mt, through the ICC profiles built in
# MuPDF): the page converted to gray and to CMYK (a Bus error on IRIX
# without -DCMS_PTR_ALIGNMENT=8, build.sh); the red rectangle a mid
# gray, and magenta and yellow without cyan
run $P/mutool draw -q -r 72 -c gray -o g.pgm t.pdf
run $P/mutool draw -q -r 72 -c cmyk -o k.pam t.pdf
if perl -e 'open F, shift or exit 1; binmode F; local $/; $_ = <F>;
	s/^P5\s+(\d+)\s+(\d+)\s+255\s// or exit 1; my ($w, $h) = ($1, $2);
	my $v = ord substr($_, 150 * $w + 70, 1);
	print "g.pgm: ${w}x$h, pixel (70,150) $v\n"; exit(($v > 30 && $v < 180) ? 0 : 1)' g.pgm; then
	:
else
	echo "g.pgm: the rectangle is not gray"; fail=1
fi
if perl -e 'open F, shift or exit 1; binmode F; local $/; $_ = <F>;
	s/^P7\n(.*?)ENDHDR\n//s or exit 1; my $hd = $1;
	my ($w) = $hd =~ /WIDTH (\d+)/; my ($h) = $hd =~ /HEIGHT (\d+)/; my ($d) = $hd =~ /DEPTH (\d+)/;
	$d == 4 or exit 1; my @p = unpack "C4", substr($_, (150 * $w + 70) * 4, 4);
	print "k.pam: ${w}x$h, pixel (70,150) @p\n"; exit(($p[0] < 60 && $p[1] > 150 && $p[2] > 150) ? 0 : 1)' k.pam; then
	:
else
	echo "k.pam: the rectangle is not magenta and yellow"; fail=1
fi

# HTML (accents, bold, a table)
cat > t.html <<'EOF'
<html><head><meta charset="utf-8"><title>mutest</title></head><body>
<h1>Brimbelle</h1><p>Un été à la <b>fenêtre</b> du château, 3 × 7 = 21 €.</p>
<table border="1"><tr><td>un</td><td>deux</td></tr></table></body></html>
EOF
run $P/mutool draw -q -r 72 -o h.png t.html
run $P/mutool draw -q -F txt -o h.txt t.html
if egrep 'Un été à la fenêtre du château, 3 × 7 = 21 €' h.txt > /dev/null; then echo "t.html: text found"; else echo "t.html: text not found"; cat h.txt; fail=1; fi
# SVG
s=/usr/brimbelle/share/icons/Adwaita/scalable/actions/media-playback-start-symbolic.svg
if [ -f $s ]; then
	run $P/mutool draw -q -w 64 -h 64 -o svg.png $s
	if [ -s svg.png ]; then echo "svg: drawn (svg.png)"; else fail=1; fi
fi

# the viewer
if [ -n "$DISPLAY" ]; then
	perl -e 'alarm 300; exec @ARGV' $P/mupdf-x11 $T/t.pdf > $T/gui.out 2>&1 &
	p=$!
	g=
	n=0
	while [ $n -lt 60 ]; do
		sleep 3
		n=`expr $n + 3`
		id=`/usr/bin/X11/xwininfo -root -tree | perl -ne 'print "$1\n" if /^\s+(0x[0-9a-f]+) "t\.pdf/' | sed 1q`
		[ -n "$id" ] || continue
		sleep 5
		g=`/usr/bin/X11/xwininfo -id $id | perl -ne '
			$x = $1 if /Absolute upper-left X:\s+(-?\d+)/; $y = $1 if /Absolute upper-left Y:\s+(-?\d+)/;
			$w = $1 if /Width:\s+(\d+)/; $h = $1 if /Height:\s+(\d+)/;
			END { print "$w $h $x $y\n" if $w }'`
		break
	done
	if [ -n "$g" ]; then
		set -- $g
		sh=`/usr/bin/X11/xwininfo -root | perl -ne 'print $1 if /Height: (\d+)/'`
		/usr/sbin/scrsave $T/shot.rgb $3 `expr $3 + $1 - 1` `expr $sh - $4 - $2` `expr $sh - $4 - 1` > /dev/null 2>&1
		/usr/sbin/imgcopy -fPNG $T/shot.rgb $T/shot.png > /dev/null 2>&1
		echo "viewer: $1 x $2 at $3,$4, after $n s (shot.png)"
	else
		echo "viewer: no window after $n s"; fail=1
	fi
	kill $p 2> /dev/null
	sleep 2
	sed 10q $T/gui.out
fi
if [ -f $T/core ]; then echo "mutest.sh: core"; fail=1; fi
if [ $fail = 0 ]; then echo "mutest.sh: PASS"; else echo "mutest.sh: FAIL"; fi
exit $fail
