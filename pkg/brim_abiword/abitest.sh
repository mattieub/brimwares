#!/bin/sh
# abitest.sh [STAGE]: check AbiWord (brim_abiword), installed or in the
# stage STAGE (the plugins of the stage through the user directory of
# plugins, its data through ABIWORD_DATADIR):
# - a page in HTML (French accents, bold, a list, a table) written by
#   AbiWord as OpenDocument, Word 2007 (docx), RTF, AbiWord (abw) and
#   PDF, and each of the first four read back as plain text, and the
#   first three as AbiWord (no page break where there was none);
# - two Word 97 documents (the test data of Apache POI, dl/poi-*.doc
#   of brimbelle: see the build script of brim_wv) read through wv;
# - on $DISPLAY: the window with a document in French (t-fr.abw) whose
#   misspelt words fote, ortografe and frase must be underlined in red
#   by the spelling (Enchant 2, Hunspell, brim_hunspell_fr) in the shot
#   of the window (shot.png, to be looked at), no core file.
# The results go to build/abiword/t (or $TMPDIR/abitest), the user files
# of AbiWord too (XDG_CONFIG_HOME, HOME). Part of brim_abiword.
S=$1
B=/usr/brimbelle
D=${BRIM:-$HOME/brimbelle}
if [ -d $D/build/abiword ]; then T=$D/build/abiword/t; else T=${TMPDIR:-$HOME}/abitest; fi
rm -rf $T
mkdir -p $T/cfg/abiword/abiword $T/home
cd $T
XDG_CONFIG_HOME=$T/cfg
HOME=$T/home
export XDG_CONFIG_HOME HOME
if [ -n "$S" ]; then
	_RLDN32_ROOT=$S:${OVROOT:-$D/build/overlay}:/
	ABIWORD_DATADIR=$S$B/share/abiword-3.0
	export _RLDN32_ROOT ABIWORD_DATADIR
	ln -s $S$B/lib32/abiword-3.0/plugins $T/cfg/abiword/abiword/plugins
fi
A=$S$B/bin/abiword
fail=0
# each conversion at most 5 minutes
abi () { perl -e 'alarm 300; exec @ARGV' $A "$@" > $T/abi.out 2>&1 || { echo "abiword $*: failed"; sed 10q $T/abi.out; fail=1; }; }

$A --version
cat > t.html <<'EOF'
<html><head><meta http-equiv="Content-Type" content="text/html; charset=UTF-8">
<title>abitest</title></head><body>
<h1>Brimbelle</h1>
<p>Un été à la <b>fenêtre</b> du château, 3 × 7 = 21 €.</p>
<ul><li>premier</li><li>second</li></ul>
<table border="1"><tr><td>un</td><td>deux</td></tr><tr><td>trois</td><td>quatre</td></tr></table>
</body></html>
EOF
for f in odt docx rtf abw pdf; do
	abi --to=$f --to-name=$T/t.$f $T/t.html
	if [ -s t.$f ]; then echo "t.$f: `ls -l t.$f | awk '{print $5}'` bytes"; else echo "t.$f: not written"; fail=1; fi
done
if perl -e 'open F, shift or exit 1; read F, $b, 5; exit($b eq "%PDF-" ? 0 : 1)' t.pdf; then echo "t.pdf: PDF"; else echo "t.pdf: not a PDF"; fail=1; fi
for f in odt docx rtf abw; do
	abi --to=txt --to-name=$T/$f.txt $T/t.$f
	if egrep 'Un été à la fenêtre du château, 3 × 7 = 21 €\.' $f.txt > /dev/null &&
	    egrep 'second' $f.txt > /dev/null && egrep 'quatre' $f.txt > /dev/null; then
		echo "$f read back: same text"
	else
		echo "$f read back: different text"; sed 12q $f.txt; fail=1
	fi
done
for f in odt docx rtf; do
	abi --to=abw --to-name=$T/$f.abw $T/t.$f
	if grep '<pbr' $f.abw > /dev/null; then
		echo "$f read back: page breaks"; grep -n '<pbr' $f.abw | sed 5q; fail=1
	else
		echo "$f read back: no page break"
	fi
done

# the Word 97 documents, through wv
for d in SampleDoc simple-table; do
	if [ -f $D/dl/poi-$d.doc ]; then
		abi --to=txt --to-name=$T/$d.txt $D/dl/poi-$d.doc
		echo "$d.doc: `wc -l < $d.txt | tr -d ' '` lines of text"; sed 4q $d.txt
		[ -s $d.txt ] || fail=1
	else
		echo "$d.doc: not found"
	fi
done

# the window
if [ -n "$DISPLAY" ]; then
	cat > t-fr.abw <<'EOA'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE abiword PUBLIC "-//ABISOURCE//DTD AWML 1.0 Strict//EN" "http://www.abisource.com/awml.dtd">
<abiword template="false" xmlns="http://www.abisource.com/awml.dtd" xml:space="preserve" version="3.0.8" fileformat="1.1" props="lang:fr-FR">
<metadata>
<m key="dc.title">abitest</m>
</metadata>
<section>
<p style="Normal"><c props="lang:fr-FR">Un été à la fenêtre du château.</c></p>
<p style="Normal"><c props="lang:fr-FR">Une fote d'ortografe dans la frase.</c></p>
</section>
</abiword>
EOA
	perl -e 'alarm 600; exec @ARGV' $A $T/t-fr.abw > $T/gui.out 2>&1 &
	p=$!
	g=
	n=0
	while [ $n -lt 120 ]; do
		sleep 5
		n=`expr $n + 5`
		# (the window of the document, of class abiword: AbiWord
		# names it after the title of the document, abitest from
		# the <title> of t.html, not after its file)
		id=`/usr/bin/X11/xwininfo -root -tree | perl -ne 'print "$1\n" if /^\s+(0x[0-9a-f]+) "[^"]*": \("abiword" "Abiword"\)\s+(\d+)x(\d+)/ && $2 > 100 && $3 > 100' | sed 1q`
		[ -n "$id" ] || continue
		sleep 20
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
		echo "window: $1 x $2 at $3,$4, after $n s (shot.png)"
	else
		echo "window: not found after $n s"; fail=1
	fi
	kill $p 2> /dev/null
	sleep 3
	sed 10q $T/gui.out
fi
for c in $T/core $T/home/core; do
	if [ -f $c ]; then echo "abitest.sh: $c"; fail=1; fi
done
if [ $fail = 0 ]; then echo "abitest.sh: PASS"; else echo "abitest.sh: FAIL"; fi
exit $fail
