#!/bin/sh
# build.sh: build libxml2 2.15.4 for brim_libxml2 with MIPSpro, brim_bash
# and brim_gmake, against brim_zlib, brim_libiconv and brim_readline, and
# install it in stage/brim_libxml2.
set -e
V=2.15.4
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) and the tests write their temporary
# files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libxml2
S=$D/stage/brim_libxml2
B=/usr/brimbelle
W=$D/build/libxml2
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/libxml2-$V.tar.xz | tar xf -
cd libxml2-$V
# The IRIX patch: xmlschemastypes.c sized a buffer with
# snprintf (NULL, 0, ...), for which the snprintf of IRIX (XPG4) returns
# -1: the decimal value of a minLength facet got a buffer of 0 bytes.
# runtest.c (a test): putenv() instead of setenv(), which IRIX has not.
patch -p1 -s < $K/libxml2-$V-irix.patch
if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (libxml2 is threaded).
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# -OPT:IEEE_NaN_inf=ON: comparisons and arithmetic with NaN and infinity
#   as IEEE 754 says. MIPSpro does not by default (x == x is taken as
#   true, !(x >= 1.0) may become x < 1.0): XPath, which computes with NaN
#   (0 div 0, number("a")), gave substring("12345", 0 div 0, 3) = "12345"
#   instead of "" (runtest, XPath/expr/strings).
# CPPFLAGS, LDFLAGS: the iconv.h of GNU libiconv (brim_libiconv), which
#   renames iconv_open (the iconv of the IRIX libc lacks most character
#   sets), zlib, readline; the run path for the tests of configure and
#   for the libraries (-Wl,: libtool takes a bare -rpath for its own).
# --with-zlib: off by default in 2.15 (reading compressed documents also
#   needs the XML_PARSE_UNZIP option now).
# --with-readline --with-history: the shell of xmllint (xmllint --shell).
# ac_cv_search_pthread_create: the libc of IRIX has weak stubs of
#   pthread_create and pthread_mutex_*, so configure found no thread
#   library; but pthread_key_create, pthread_once, pthread_getspecific,
#   which libxml2 uses, are only in libpthread: libxml2.so needs it.
# --without-python: see the release notes. Schematron (off by default,
#   to be removed in 2.16) is not built.
ac_cv_search_pthread_create=-lpthread \
CC="c99 -n32" CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196" \
CPPFLAGS="-I$B/include" LDFLAGS="-L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --disable-dependency-tracking \
	--enable-shared --enable-static --with-zlib --with-readline \
	--with-history --with-iconv --without-python > $W/configure.log 2>&1 ||
	{ tail -30 $W/configure.log >&2; exit 1; }
egrep "checking for (readline|history|zlib|libiconv)" $W/configure.log
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log`"

# the tests, each program on its own (gmake check stops at the first
# that fails): runtest (the parser, writer, XPath, schemas, RELAX NG...
# against the results of the archive), testrecurse, testapi, testchar,
# testdict, testparser, testcatalog, testModule, and the script of
# xmllint, as gmake check runs them. runxmlconf and runsuite need the W3C test suites
# (xmlconf, xstc), which are not in the archive.
T="runtest testrecurse testapi testcatalog testchar testdict testparser testModule"
gmake $T testdso.la > $W/check-build.log 2>&1 || { tail -20 $W/check-build.log >&2; exit 1; }
bad=
for t in $T; do
	./$t > $W/check-$t.log 2>&1 && r=0 || r=$?
	l=`tail -2 $W/check-$t.log | tr '\n' ' ' | cut -c1-110`
	echo "$t: rc=$r: $l"
	[ $r = 0 ] || bad="$bad $t"
done
sh test/scripts/test.sh ./xmllint > $W/check-xmllint.log 2>&1 && r=0 || r=$?
echo "test.sh: rc=$r: `tail -1 $W/check-xmllint.log`"
[ $r = 0 ] || bad="$bad test.sh"
if [ -n "$bad" ]; then echo "build.sh: tests failed:$bad" >&2; exit 1; fi

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
# xmllint, xmlcatalog: libtool cannot relink programs against libraries
# in DESTDIR on IRIX, and installed its wrapper scripts. Link them by
# hand against the staged library, as libtool would (its relink_command),
# with /usr/brimbelle/lib32 as the only run path.
for p in xmllint xmlcatalog; do
	c99 -n32 -mips4 -TARG:proc=r12000 -O2 -o $S$B/bin/$p $p-*.o \
		-L$S$B/lib32 -L$B/lib32 -lhistory -lreadline -lxml2 -lpthread -lz -liconv -lm \
		-Wl,-rpath,$B/lib32
	/usr/bin/strip $S$B/bin/$p
done
# the man pages: made with xsltproc and DocBook only with --with-docs;
# the archive has them made
mkdir -p $S$B/share/man/man1
cp dist-doc/xmllint.1 dist-doc/xmlcatalog.1 doc/xml2-config.1 $S$B/share/man/man1/
cd $S$B
rm -f lib32/*.la
rm -rf share/doc
file bin/* lib32/libxml2.so.*.*
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in lib32/libxml2.so.*.* bin/xmllint bin/xmlcatalog; do
	echo "$f:" `elfdump -L $f | egrep 'SONAME|NEEDED|RPATH' | awk '{print $3}'`
	case "`elfdump -L $f | egrep RPATH`" in
	*build*|*stage*) echo "build.sh: $f: bad run path" >&2; exit 1 ;;
	esac
done
elfdump -L lib32/libxml2.so.*.* | egrep 'NEEDED.*libpthread' > /dev/null ||
	{ echo "build.sh: libxml2 without libpthread" >&2; exit 1; }

# the staged programs on the staged library (_RLDN32_ROOT puts the stage
# before the run path): the features, the processing of glib-compile-
# resources (--nonet --noblanks --output), a document in ISO-8859-15
# (GNU libiconv), XPath, a compressed document (zlib), a broken one
mkdir -p $W/t
cat > $W/t/a.xml <<'EOX'
<?xml version="1.0"?>
<!DOCTYPE a [ <!ELEMENT a (b*)> <!ELEMENT b (#PCDATA)> <!ATTLIST b v CDATA #IMPLIED> ]>
<a>
  <b v="2.5">one</b>
  <b>two</b>
</a>
EOX
printf '<?xml version="1.0" encoding="ISO-8859-15"?>\n<c>\351t\351 \244</c>\n' > $W/t/l9.xml
printf '<a><b></a>\n' > $W/t/bad.xml
gzip -c $W/t/a.xml > $W/t/a.xml.gz
(
_RLDN32_ROOT=$S:/
export _RLDN32_ROOT
cd $S$B/bin
./xmllint --version 2>&1 | sed -n '1p;$p'
./xmllint --nonet --valid --noblanks --output $W/t/out.xml $W/t/a.xml
cat $W/t/out.xml
./xmllint --xpath 'count(//b) + number(//b/@v)' $W/t/a.xml; echo
./xmllint --encode UTF-8 $W/t/l9.xml | od -c | sed -n '3,4p'
./xmllint --noout --valid $W/t/a.xml.gz
if ./xmllint --noout $W/t/bad.xml > $W/t/bad.out 2>&1; then
	echo "build.sh: xmllint bad.xml passed" >&2; exit 1
fi
sed 1q $W/t/bad.out
./xmlcatalog --create > /dev/null
)	# no "|| exit 1": it would turn off set -e in the subshell
# the ABI between gcc and MIPSpro: GTK, librsvg and the other gcc-built
# packages of brimbelle call this library built with MIPSpro (doubles in
# XPath results, varargs, threads with the per-thread state of libxml2,
# the error callback, iconv)
cat > $W/abi.c <<'EOC'
#include <stdio.h>
#include <string.h>
#include <pthread.h>
#include <libxml/parser.h>
#include <libxml/xpath.h>
#include <libxml/xmlstring.h>
#include <libxml/xmlerror.h>

static const char doc1[] = "<?xml version='1.0' encoding='ISO-8859-15'?>"
	"<a><b v='2.5'>\351t\351 \244</b><b/></a>";
static int errors;

static void
on_error (void *data, const xmlError *e)
{
	if (e->line == 1 && e->domain == XML_FROM_PARSER)
		errors++;
}

static void *
worker (void *arg)
{
	int i, bad = 0;

	for (i = 0; i < 200; i++) {
		xmlDocPtr d = xmlReadMemory (doc1, sizeof doc1 - 1, "t.xml", NULL, 0);
		if (d == NULL || strcmp ((char *) xmlDocGetRootElement (d)->name, "a") != 0)
			bad = 1;
		xmlFreeDoc (d);
	}
	return bad ? arg : NULL;
}

int
main (void)
{
	int bad = 0, i;
	xmlDocPtr d;
	xmlXPathContextPtr x;
	xmlXPathObjectPtr o;
	xmlChar *s, buf[64];
	pthread_t t[2];
	void *r;

	xmlInitParser ();
	d = xmlReadMemory (doc1, sizeof doc1 - 1, "t.xml", NULL, 0);
	x = xmlXPathNewContext (d);
	o = xmlXPathEvalExpression (BAD_CAST "count(//b) + number(//b/@v)", x);
	if (o == NULL || o->type != XPATH_NUMBER || o->floatval != 4.5)
		bad |= 1;
	printf ("xpath: %g\n", o ? o->floatval : -1.0);
	xmlXPathFreeObject (o);
	xmlXPathFreeContext (x);
	s = xmlNodeGetContent (xmlDocGetRootElement (d)->children);
	if (s == NULL || strcmp ((char *) s, "\303\251t\303\251 \342\202\254") != 0)
		bad |= 2;
	xmlFree (s);
	xmlFreeDoc (d);
	xmlStrPrintf (buf, sizeof buf, "%s %d %.2f %ld", "x", 3, 2.5, 1L << 30);
	if (strcmp ((char *) buf, "x 3 2.50 1073741824") != 0)
		bad |= 4;
	printf ("xmlStrPrintf: %s\n", buf);
	xmlSetStructuredErrorFunc (NULL, on_error);
	d = xmlReadMemory ("<a><b></a>", 10, "bad.xml", NULL, 0);
	if (d != NULL || errors == 0)
		bad |= 8;
	xmlSetStructuredErrorFunc (NULL, NULL);
	for (i = 0; i < 2; i++)
		pthread_create (&t[i], NULL, worker, &t[i]);
	for (i = 0; i < 2; i++) {
		pthread_join (t[i], &r);
		if (r != NULL)
			bad |= 16;
	}
	xmlCleanupParser ();
	if (bad)
		printf ("abi: FAILED (%d)\n", bad);
	else
		printf ("abi: ok\n");
	return bad;
}
EOC
$B/gcc-4.7/bin/gcc -mabi=n32 -mips4 -O2 -D_SGI_MP_SOURCE -I$S$B/include/libxml2 \
	-o $W/abi $W/abi.c -L$S$B/lib32 -L$B/lib32 -lxml2 -lpthread -Wl,-rpath,$B/lib32
_RLDN32_ROOT=$S:/ $W/abi || { echo "build.sh: the ABI test failed" >&2; exit 1; }

mkdir -p src/brim_libxml2
cp $D/dl/libxml2-$V.tar.xz $K/libxml2-$V-irix.patch src/brim_libxml2/
find . \( -type f -o -type l \) -print | sort | egrep -v '/include/'
echo "`find include -type f -print | wc -l` headers"
