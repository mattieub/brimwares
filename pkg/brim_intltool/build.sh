#!/bin/sh
# build.sh: build intltool 0.51.0 (the tools that put the translations
# of po/ into .desktop, XML and schemas files) for brim_intltool, with
# the patches of Fedora (intltool 0.51.0); it is Perl (brim_perl) and
# needs XML::Parser (brim_perl_xml_parser). Install it in
# stage/brim_intltool, check it, run its tests (gmake check).
# Gnumeric (brim_gnumeric) needs it to build.
# "build.sh again": go on in the tree of the last run.
set -e
V=0.51.0
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_intltool
S=$D/stage/brim_intltool
B=/usr/brimbelle
W=$D/build/intltool
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
# XML::Parser and what it needs: installed, or staged
PERLSTAGE="brim_perl_class_inspector:Class::Inspector
	brim_perl_file_sharedir:File::ShareDir
	brim_perl_xml_parser:XML::Parser"
. $D/tools/perlstage.sh

if [ "$1" = again ] && [ -f $W/intltool-$V/config.status ]; then
	cd $W/intltool-$V
else
rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/intltool-$V.tar.gz | tar xf -
cd intltool-$V
# the patches of Fedora (src/brim_intltool):
# - intltool-perl5.26-regex-fixes.patch (Debian): the unescaped "{" of
#   the regular expressions of intltool-update, an error since Perl 5.30
#   (brim_perl 5.44);
# - intltool-merge-Create-cache-file-atomically.patch,
#   intltool-cache-race.patch: the cache of intltool-merge, written by
#   parallel makes;
# - intltool_distcheck-fix.patch: intltool-update -m in a build
#   directory apart.
for p in intltool-perl5.26-regex-fixes intltool-merge-Create-cache-file-atomically \
	intltool_distcheck-fix intltool-cache-race; do
	/usr/sbin/patch -p1 -s < $K/$p.patch
done
find . -name "*.orig" -print | xargs rm -f
bash ./configure --prefix=$B --mandir=$B/share/man > $W/configure.out 2>&1 ||
	{ tail -20 $W/configure.out >&2; exit 1; }
egrep 'perl|XML::Parser' $W/configure.out || true
fi

gmake > $W/make.log 2>&1 || { tail -20 $W/make.log >&2; exit 1; }
if gmake check > $W/check.log 2>&1; then echo "gmake check: PASS"; else echo "gmake check: FAIL"; fi
egrep '^(PASS|FAIL|ERROR|SKIP|XFAIL|XPASS|# )' $W/check.log | sort | uniq -c | sort -rn | sed 12q || true
egrep '^FAIL|^ERROR' $W/check.log | sed 10q || true

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
cd $S$B
head -1 bin/intltool-merge
for f in `find . -type f -print`; do
	if /usr/bin/strings -a $f | egrep "/usr/(local|nekoware)|$D/" > $W/paths.txt; then
		echo "build.sh: $f:" >&2; sort -u $W/paths.txt | sed 5q >&2; exit 1
	fi
done

# the staged tools: a .desktop file and an XML file translated from a
# French po file (intltool-merge -d, -x: XML::Parser), and the strings
# taken out of them (intltool-extract)
mkdir -p $W/t/po
cd $W/t
printf '[Desktop Entry]\nType=Application\n_Name=Spreadsheet\n_Comment=Edit tables\n' > t.desktop.in
printf '<?xml version="1.0" encoding="UTF-8"?>\n<app>\n  <_summary>Edit tables</_summary>\n</app>\n' > t.xml.in
cat > po/fr.po <<'EOP'
msgid ""
msgstr ""
"Content-Type: text/plain; charset=UTF-8\n"

msgid "Spreadsheet"
msgstr "Tableur"

msgid "Edit tables"
msgstr "Éditer des tableaux"
EOP
echo fr > po/LINGUAS
(
LC_ALL=C
export LC_ALL
$S$B/bin/intltool-merge -d -u po t.desktop.in t.desktop
$S$B/bin/intltool-merge -x -u po t.xml.in t.xml
$S$B/bin/intltool-extract --type=gettext/xml t.xml.in
$S$B/bin/intltool-update --version | sed 1q
) > t.out 2>&1 || { cat t.out >&2; exit 1; }
cat t.out t.desktop t.xml
egrep '^Name\[fr\]=Tableur$' t.desktop > /dev/null &&
	egrep '^Comment\[fr\]=Éditer des tableaux$' t.desktop > /dev/null &&
	egrep '<summary xml:lang="fr">Éditer des tableaux</summary>' t.xml > /dev/null &&
	egrep 'N_\("Edit tables"\)' t.xml.in.h > /dev/null ||
	{ echo "build.sh: intltool gave a wrong answer" >&2; exit 1; }

cd $S$B
mkdir -p src/brim_intltool
cp $D/dl/intltool-$V.tar.gz $K/*.patch src/brim_intltool/
cd $S
find . \( -type f -o -type l \) -print | sort
