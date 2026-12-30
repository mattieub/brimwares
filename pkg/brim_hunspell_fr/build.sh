#!/bin/sh
# build.sh: install the French dictionaries of Grammalecte 7.7 for
# Hunspell (and so enchant, AbiWord, Gnumeric...) in
# stage/brim_hunspell_fr, as Fedora does (hunspell-fr): the dictionary
# "toutes variantes" (the classic and the 1990 reformed spellings) as
# fr_FR, and fr_BE, fr_CA, fr_CH, fr_LU and fr_MC as links to it (and
# fr, the French locale of IRIX). Checks French words with the hunspell
# of brim_hunspell (installed, or its stage through tools/overlay.sh).
# Nothing to compile.
set -e
V=7.7
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_hunspell_fr
S=$D/stage/brim_hunspell_fr
B=/usr/brimbelle
W=$D/build/hunspell_fr
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
OVERLAY="brim_hunspell"
. $D/tools/overlay.sh

rm -rf $W $S
mkdir -p $W $S$B/share/hunspell $S$B/share/doc/brim_hunspell_fr
cd $W
unzip -q $D/dl/hunspell-french-dictionaries-v$V.zip
ls -l
cp fr-toutesvariantes.aff $S$B/share/hunspell/fr_FR.aff
cp fr-toutesvariantes.dic $S$B/share/hunspell/fr_FR.dic
cp README_dict_fr.txt $S$B/share/doc/brim_hunspell_fr/
cd $S$B/share/hunspell
# and fr: the French locale of IRIX is fr (LANG=fr), and hunspell takes
# the name of its dictionary from LC_ALL, LC_MESSAGES or LANG
for l in fr fr_BE fr_CA fr_CH fr_LU fr_MC; do
	ln -s fr_FR.aff $l.aff
	ln -s fr_FR.dic $l.dic
done
chmod 644 $S$B/share/hunspell/*.aff $S$B/share/hunspell/*.dic $S$B/share/doc/brim_hunspell_fr/*
sed 1q fr_FR.aff
egrep '^SET ' fr_FR.aff

# words of both spellings, a plural, a conjugation, an elision, and
# words with a wrong accent or none (with their suggestions)
cd $W
cat > words.txt <<'EOF'
été
château
fenêtres
nénuphar
nénufar
évènement
événement
aimeraient
l'ordinateur
chateau
fenetre
élèphant
EOF
hunspell -v | sed 1q
hunspell -d $S$B/share/hunspell/fr_FR -i UTF-8 -a < words.txt > hun.out 2>&1 || { cat hun.out >&2; exit 1; }
cat hun.out
# 9 words good (* or + with its root; l'ordinateur may be read as two),
# only the 3 wrong ones refused, with the right word among the
# suggestions
[ `egrep -c '^[*+]' hun.out` -ge 9 ] && [ `egrep -c '^[&#]' hun.out` = 3 ] &&
	egrep '^& chateau .*château' hun.out > /dev/null &&
	egrep '^& fenetre .*fenêtre' hun.out > /dev/null &&
	egrep '^& élèphant .*éléphant' hun.out > /dev/null ||
	{ echo "build.sh: hunspell gave a wrong answer" >&2; exit 1; }
# the same through the links (the dictionary of Belgium)
echo "chateau" | hunspell -d $S$B/share/hunspell/fr_BE -i UTF-8 -a | egrep '^& chateau .*château' > /dev/null ||
	{ echo "build.sh: fr_BE: wrong answer" >&2; exit 1; }
# the dictionary of the locale fr of IRIX, found by its name in DICPATH,
# the words read and written in ISO 8859-1 (the charset of that locale:
# hunspell converts them to and from UTF-8 with iconv)
printf 'chateau\n' | DICPATH=$S$B/share/hunspell LANG=fr hunspell -a > hunl.out 2>&1 || true
cat hunl.out
perl -ne '$ok = 1 if /^& chateau .*ch\xe2teau/; END { exit !$ok }' hunl.out ||
	{ echo "build.sh: LANG=fr: wrong answer" >&2; exit 1; }

cd $S$B
mkdir -p src/brim_hunspell_fr
cp $D/dl/hunspell-french-dictionaries-v$V.zip src/brim_hunspell_fr/
cd $S
find . \( -type f -o -type l \) -print | sort
