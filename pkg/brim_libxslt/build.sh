#!/bin/sh
# build.sh: build libxslt 1.1.45 (XSLT 1.0: libxslt, the EXSLT
# extensions libexslt, xsltproc) for brim_libxslt with MIPSpro, brim_bash
# and brim_gmake, against brim_libxml2, and install it in
# stage/brim_libxslt. Runs its tests (gmake check: runtest, the XSLT
# test suites of the archive).
set -e
V=1.1.45
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) and the tests write their temporary
# files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libxslt
S=$D/stage/brim_libxslt
B=/usr/brimbelle
W=$D/build/libxslt
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/libxslt-$V.tar.xz | tar xf -
cd libxslt-$V
if [ -f $K/libxslt-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/libxslt-$V-irix.patch
	find . -name '*.orig' -print | xargs rm -f
fi

# As brim_libxml2:
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library.
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# -OPT:IEEE_NaN_inf=ON: comparisons and arithmetic with NaN and infinity
#   as IEEE 754 says (XPath computes with NaN; format-number of NaN and
#   Infinity).
# LDFLAGS: the run path, for the tests of configure and for the
#   libraries (-Wl,: libtool takes a bare -rpath for its own).
# --without-python: no Python bindings (as brim_libxml2).
# --without-crypto: no crypto functions of EXSLT (crypto:md5, sha1,
#   rc4_encrypt...): with them libexslt would need libgcrypt and
#   libgpg-error (brim_libgcrypt, brim_libgpg_error).
CC="c99 -n32" CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196" \
CPPFLAGS="-I$B/include" LDFLAGS="-L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --disable-dependency-tracking \
	--enable-shared --disable-static --without-python --without-crypto \
	> $W/configure.log 2>&1 || { tail -30 $W/configure.log >&2; exit 1; }
egrep "^checking (for libxml|for LIBXML|for gcrypt|whether to)" $W/configure.log || true
if gmake -k > $W/make.log 2>&1; then :; else
	perl -ne 'if ($e) { s/^\s+//; print "$f: $_"; $e = 0 } if (/^cc-\d+ c99: ERROR File = (\S+), Line = (\d+)/) { $f = "$1:$2"; $e = 1 }' $W/make.log | sort -u >&2
	tail -10 $W/make.log >&2
	exit 1
fi
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`"
perl -ne 'if ($w) { s/^\s+//; print "$c $_"; $w = 0 } if (/^(cc-\d+) c99: WARNING/) { $c = $1; $w = 1 }' $W/make.log |
	sort | uniq -c | sort -rn | sed 15q

# the tests: runtest (the REC, general, exslt, numbers, keys, encoding...
# suites of the archive, each result compared with the expected one)
gmake check > $W/check.log 2>&1 && r=0 || r=$?
echo "gmake check: rc=$r"
egrep -i '^(PASS|FAIL|ERROR|XFAIL|XPASS|SKIP)|tests?.*(passed|failed|errors?)|^Total' $W/check.log | sort | uniq -c | sed 20q || true
[ $r = 0 ] || { tail -30 $W/check.log >&2; exit 1; }

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
# xsltproc: libtool cannot relink programs against libraries in DESTDIR
# on IRIX, and installs its wrapper script or the program with the build
# directory in its run path. Linked by hand against the staged
# libraries, with /usr/brimbelle/lib32 as the only run path.
c99 -n32 -mips4 -TARG:proc=r12000 -O2 -o $S$B/bin/xsltproc xsltproc/xsltproc.o \
	-L$S$B/lib32 -L$B/lib32 -lexslt -lxslt -lxml2 -lm -Wl,-rpath,$B/lib32
/usr/bin/strip $S$B/bin/xsltproc
cd $S$B
rm -f lib32/*.la
rm -rf share/doc share/gtk-doc
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in `find . -type f -print | sort`; do
	case "`file $f`" in *ELF*) ;; *) continue ;; esac
	echo "$f:" `elfdump -L $f | egrep 'SONAME|NEEDED|RPATH' | awk '{print $3}'`
	case "`elfdump -L $f | egrep RPATH || true`" in
	*build*|*stage*|*overlay*) echo "build.sh: $f: bad run path" >&2; exit 1 ;;
	esac
done
# no path of /usr/local, Nekoware or the build: the ELF files as gendist
# ships them, stripped (MIPSpro writes DWARF even without -g)
for f in `find . -type f -print`; do
	g=$f
	case "`file $f`" in
	*ELF*) cp $f $W/strip.tmp; /usr/bin/strip -f $W/strip.tmp; g=$W/strip.tmp ;;
	esac
	if /usr/bin/strings -a $g | egrep "/usr/(local|nekoware)|$D/" > $W/paths.txt; then
		echo "build.sh: $f:" >&2; sort -u $W/paths.txt | sed 5q >&2; exit 1
	fi
done
sh $D/tools/symcheck.sh $S > $W/sym.list ||
	{ echo "build.sh: symbols that no library defines:" >&2; cat $W/sym.list >&2; exit 1; }

# the staged xsltproc on the staged libraries: a transformation with
# EXSLT (math:max, str:tokenize), a key, format-number with NaN, an
# xsl:output in ISO-8859-1
mkdir -p $W/t
cat > $W/t/a.xml <<'EOX'
<?xml version="1.0"?>
<list><n>3</n><n>11</n><n>7</n><w>un deux trois</w></list>
EOX
cat > $W/t/a.xsl <<'EOX'
<?xml version="1.0"?>
<xsl:stylesheet version="1.0" xmlns:xsl="http://www.w3.org/1999/XSL/Transform"
  xmlns:math="http://exslt.org/math" xmlns:str="http://exslt.org/strings"
  extension-element-prefixes="math str">
<xsl:output method="text" encoding="ISO-8859-1"/>
<xsl:key name="k" match="n" use="."/>
<xsl:template match="/">max=<xsl:value-of select="math:max(//n)"/>
tokens=<xsl:value-of select="count(str:tokenize(//w))"/>
key=<xsl:value-of select="count(key('k', '7'))"/>
nan=<xsl:value-of select="format-number(number('x'), '#.00')"/>
sum=<xsl:value-of select="format-number(sum(//n) div 3, '#.000')"/>
e=&#233;
</xsl:template>
</xsl:stylesheet>
EOX
(
_RLDN32_ROOT=$S:/
export _RLDN32_ROOT
$S$B/bin/xsltproc --version | sed 3q
$S$B/bin/xsltproc $W/t/a.xsl $W/t/a.xml > $W/t/out.txt
cat $W/t/out.txt | od -c | tail -3 | sed 2q
cat $W/t/out.txt
egrep '^max=11$' $W/t/out.txt > /dev/null && egrep '^tokens=3$' $W/t/out.txt > /dev/null &&
	egrep '^key=1$' $W/t/out.txt > /dev/null && egrep '^nan=NaN$' $W/t/out.txt > /dev/null &&
	egrep '^sum=7\.000$' $W/t/out.txt > /dev/null ||
	{ echo "build.sh: xsltproc gave a wrong result" >&2; exit 1; }
)

mkdir -p src/brim_libxslt
cp $D/dl/libxslt-$V.tar.xz src/brim_libxslt/
if [ -f $K/libxslt-$V-irix.patch ]; then cp $K/libxslt-$V-irix.patch src/brim_libxslt/; fi
cd $S
find . \( -type f -o -type l \) -print | sort | egrep -v '/include/'
echo "`find . -type f -print | egrep -c '/include/' || true` headers"
