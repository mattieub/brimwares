#!/bin/sh
# mkdist.sh PRODUCT: package what pkg/PRODUCT/build.sh installed in
# stage/PRODUCT. Adds the release notes and the distribution files (spec,
# idb, build script) to the stage, writes the idb, runs gendist into
# dist/PRODUCT and makes dist/PRODUCT-VERSION.tardist.
# VERSION is read from the "# tardist" line of the spec file.
# The inst version of every image is the build hour, YYYYMMDDHH, so that
# inst sees each new build as an upgrade; it is kept in pkg/PRODUCT/
# PRODUCT.instver and is always above the previous one (two builds in the
# same hour: previous + 1). The "version" lines of PRODUCT.spec are
# replaced in the copy given to gendist and shipped in dist/.
D=${BRIM:-$HOME/brimbelle}
P=$1
K=$D/pkg/$P
S=$D/stage/$P
[ -n "$P" ] && [ -f $K/$P.spec ] && [ -d $S/usr ] || { echo "usage: mkdist.sh PRODUCT (needs pkg/PRODUCT and stage/PRODUCT)" >&2; exit 1; }
V=`awk '$1 == "#" && $2 == "tardist" { print $3 }' $K/$P.spec`
[ -n "$V" ] || { echo "mkdist: no '# tardist VERSION' line in $P.spec" >&2; exit 1; }
IV=`date +%Y%m%d%H`
if [ -f $K/$P.instver ]; then
	L=`cat $K/$P.instver`
	[ $IV -gt $L ] || IV=`expr $L + 1`
fi

# a file of the stage pointing into Nekoware or /usr/local would fail on a plain IRIX
# (release notes, build scripts and sources may name them: they are not run).
# ld32 records its command line (gcc -L paths) in each binary: not a dependency.
# pkg/PRODUCT/PRODUCT.stray may list files that only name such a path
# (documentation, a default search directory): one egrep regex per line,
# matched on the path below the stage, with the reason in a # comment.
T=$D/build/mkdist.$$
A=$D/build/mkdist.ok.$$
: > $T
: > $A
if [ -f $K/$P.stray ]; then sed 's/[ 	]*#.*//; /^[ 	]*$/d' $K/$P.stray > $A; fi
R=$S/usr
[ -d $S/etc ] && R="$S/usr $S/etc"
# one perl for all the files (tools/strayscan.pl): the loop of the shell
# ran six programs a file, 40 minutes for the 10146 files of brim_python3
find $R -type f -print | egrep -v '/usr/brimbelle/(relnotes|dist|src)/' |
	perl $D/tools/strayscan.pl $S $A > $T ||
	{ rm -f $T $A; echo "mkdist: the check of /usr/local failed" >&2; exit 1; }
rm -f $A
if [ -s $T ]; then
	echo "mkdist: files that mention /usr/nekoware or /usr/local:" >&2
	sed 's/^/  /' $T >&2
	[ -n "$MKDIST_FORCE" ] || { rm -f $T; echo "mkdist: stop (MKDIST_FORCE=1 to go on)" >&2; exit 1; }
fi
rm -f $T

# the files of a bin, sbin or libexec directory must be executable: an old
# install-sh -c without -m keeps the 0644 of a script written with > or
# rewritten with sed (brim_less 710-1, brim_expect 5.45.4-1)
find $S -type f ! -perm -0111 -print | egrep '/(bin|sbin|libexec)/[^/]*$' > $T || true
if [ -s $T ]; then
	echo "mkdist: programs without the execute permission:" >&2
	sed 's/^/  /' $T >&2
	[ -n "$MKDIST_FORCE" ] || { rm -f $T; echo "mkdist: stop (MKDIST_FORCE=1 to go on)" >&2; exit 1; }
fi
rm -f $T

# man pages: the IRIX man, which runs the formatter of brim_mandoc
# (MANFMTCMD) each time a page is read, finds a source page only in a
# directory man1 to man8, manl, mann, mano, manp or manD (or LANG/manX),
# named NAME.SUFFIX with a suffix that begins with a section (x.1, x.3x,
# x.1m), not compressed: it uncompresses only the preformatted cat pages
if [ -d $S/usr/brimbelle/share/man ]; then
	(cd $S/usr/brimbelle/share/man && find . \( -type f -o -type l \) -print) |
		sed 's|^\./||' |
		egrep -v '^([A-Za-z_.@-]+/)?man[1-8lnopD]/[^/]+\.[1-8lnopD][^/.]*$' > $T || true
	if [ -s $T ]; then
		echo "mkdist: man pages that the IRIX man cannot find (share/man):" >&2
		sed 's/^/  /' $T >&2
		[ -n "$MKDIST_FORCE" ] || { rm -f $T; echo "mkdist: stop (MKDIST_FORCE=1 to go on)" >&2; exit 1; }
	fi
	rm -f $T
fi

# objects that use the global errno where libpthread may give a second
# one (tools/errnocheck.sh; brim_git 2.56.1, brim_libiconv 1.19.1): a
# warning only, the fix is to build with -D_SGI_MP_SOURCE
sh $D/tools/errnocheck.sh $S > $T
if [ -s $T ]; then
	echo "mkdist: warning: global errno with libpthread (build with -D_SGI_MP_SOURCE):" >&2
	sed "s|^$S/|  |" $T >&2
fi
rm -f $T

mkdir -p $S/usr/brimbelle/relnotes $S/usr/brimbelle/dist
cp $K/$P.txt $S/usr/brimbelle/relnotes/$P.txt
sed "s/^\\([ 	]*version[ 	][ 	]*\\)[0-9][0-9]*[ 	]*\$/\\1$IV/" $K/$P.spec \
	> $S/usr/brimbelle/dist/$P.spec
grep "^[ 	]*version $IV\$" $S/usr/brimbelle/dist/$P.spec > /dev/null || {
	echo "mkdist: no image version line in $P.spec" >&2; exit 1; }
cp $K/build.sh $S/usr/brimbelle/dist/$P.build.sh
if [ -f $K/check.sh ]; then cp $K/check.sh $S/usr/brimbelle/dist/$P.check.sh; fi
cp $K/$P.map $S/usr/brimbelle/dist/$P.map
: > $S/usr/brimbelle/dist/$P.idb
$D/tools/mkidb.sh $S $K/$P.map > $K/$P.idb || exit 1
cp $K/$P.idb $S/usr/brimbelle/dist/$P.idb

rm -rf $D/dist/$P
mkdir -p $D/dist/$P
/usr/sbin/gendist -rbase $S -sbase $S -idb $K/$P.idb -spec $S/usr/brimbelle/dist/$P.spec \
	-dist $D/dist/$P -all || exit 1
cd $D/dist/$P && tar cf ../$P-$V.tardist * || exit 1
echo $IV > $K/$P.instver
echo "mkdist: $P $V, inst version $IV"
ls -l $D/dist/$P $D/dist/$P-$V.tardist
