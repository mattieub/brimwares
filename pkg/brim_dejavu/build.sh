#!/bin/sh
# build.sh: stage the DejaVu 2.37 fonts for brim_dejavu: the TrueType
# fonts as released (built from their sources with FontForge by the
# DejaVu project), with their fontconfig rules, and check them with the
# fontconfig of brimbelle.
set -e
V=2.37
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_dejavu
S=$D/stage/brim_dejavu
B=/usr/brimbelle
W=$D/build/dejavu
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

rm -rf $W
mkdir -p $W
cd $W
bzip2 -dc $D/dl/dejavu-fonts-ttf-$V.tar.bz2 | tar xf -
rm -rf $S
mkdir -p $S$B/share/fonts/dejavu $S$B/share/fontconfig/conf.avail \
	$S$B/etc/fonts/conf.d
cp dejavu-fonts-ttf-$V/ttf/*.ttf $S$B/share/fonts/dejavu/
cp dejavu-fonts-ttf-$V/fontconfig/*.conf $S$B/share/fontconfig/conf.avail/
chmod 644 $S$B/share/fonts/dejavu/*.ttf $S$B/share/fontconfig/conf.avail/*.conf
# the rules of DejaVu in conf.d, as fontconfig links its own: 57-dejavu-*
# (DejaVu for Bitstream Vera, and DejaVu among the generic families);
# the 20-unhint-small-dejavu-* rules (no hinting under 8 points) stay in
# conf.avail
for f in 57-dejavu-sans.conf 57-dejavu-sans-mono.conf 57-dejavu-serif.conf; do
	ln -s ../../../share/fontconfig/conf.avail/$f $S$B/etc/fonts/conf.d/$f
done

# the fonts with the fontconfig of brimbelle: its conf.d and the staged
# one, only the staged fonts
mkdir -p $W/cache
cat > $W/fonts.conf <<EOC
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig>
	<dir>$S$B/share/fonts</dir>
	<cachedir>$W/cache</cachedir>
	<include>$B/etc/fonts/conf.d</include>
	<include>$S$B/etc/fonts/conf.d</include>
</fontconfig>
EOC
(
FONTCONFIG_FILE=$W/fonts.conf
export FONTCONFIG_FILE
echo "== fc-cache"; /usr/bin/time fc-cache
n=`fc-list | wc -l`
echo "== fc-list: $n fonts"
if [ $n -ne `ls $S$B/share/fonts/dejavu/*.ttf | wc -l` ]; then
	echo "build.sh: fontconfig did not read every font" >&2; exit 1
fi
fc-list : family style fontformat | sort
for p in monospace sans-serif serif 'Bitstream Vera Sans Mono' \
	'DejaVu Sans:bold:oblique' 'DejaVu Sans:condensed' \
	'DejaVu Sans:light' 'DejaVu Math TeX Gyre'; do
	printf '%-26s ' "$p"; fc-match "$p"
done
for l in fr de el ru he ar; do
	printf 'lang %s: ' $l; fc-list :lang=$l family | sort -u | tr '\n' ' '; echo
done
)
mkdir -p $S$B/src/brim_dejavu
cp $D/dl/dejavu-fonts-ttf-$V.tar.bz2 $S$B/src/brim_dejavu/
cd $S$B
find . \( -type f -o -type l \) -print | sort
