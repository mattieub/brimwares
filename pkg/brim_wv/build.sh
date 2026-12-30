#!/bin/sh
# build.sh: build wv 1.2.9 (the library that reads Microsoft Word 2000,
# 97, 95 and 6 documents, used by AbiWord; and its programs wvWare,
# wvSummary, wvRTF...) for brim_wv with MIPSpro, brim_bash and
# brim_gmake, against brim_libgsf (installed, or its stage through
# tools/overlay.sh), brim_glib, brim_libpng and brim_zlib, and install
# it in stage/brim_wv. wv has no test suite: two Word 97 documents of
# the test data of Apache POI (in dl/, see below) are converted by the
# staged wvWare.
set -e
V=1.2.9
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) write their temporary files in
# TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_wv
S=$D/stage/brim_wv
B=/usr/brimbelle
W=$D/build/wv
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
OVERLAY="brim_libgsf brim_automake"
. $D/tools/overlay.sh

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/wv-$V.tar.gz | tar xf -
cd wv-$V
if [ -f $K/wv-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/wv-$V-irix.patch
	find . -name '*.orig' -print | xargs rm -f
fi
# the install-sh of wv (the install.sh of X11R5) knows no -d, with which
# the makefiles make the installation directories (cp: Illegal option
# -- d): that of automake 1.20 (brim_automake, installed or staged)
# instead
for d in $B $OV; do
	if [ -f $d/share/automake-1.20/install-sh ]; then
		cp $d/share/automake-1.20/install-sh install-sh
		break
	fi
done
egrep '^scriptversion=' install-sh || { echo "build.sh: no install-sh of automake" >&2; exit 1; }

cat > $W/pkg-config <<'EOP'
#!/bin/sh
# pkg-config without the -pthread that MIPSpro does not know
out=`/usr/brimbelle/bin/pkg-config "$@"` || exit $?
[ -n "$out" ] && echo "$out" | sed 's/-pthread//g'
exit 0
EOP
chmod 755 $W/pkg-config
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library.
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# LDFLAGS: the overlay (libgsf not installed yet), the run path, for the
#   tests of configure and for the library (-Wl,: libtool takes a bare
#   -rpath for its own).
# --with-libwmf: no (not in brimbelle: the WMF pictures of documents are
#   not converted).
# --with-zlib, --with-png without a directory: with one, configure adds
#   -L DIR/lib (not lib32) to the link and to wv-1.0.pc.
CC="c99 -n32" CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196" \
CPPFLAGS="-I$B/include" LDFLAGS="-L$OV/lib32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
PKG_CONFIG=$W/pkg-config \
bash ./configure --prefix=$B --libdir=$B/lib32 --disable-dependency-tracking \
	--enable-shared --disable-static --with-zlib --with-png --without-libwmf \
	> $W/configure.log 2>&1 || { tail -30 $W/configure.log >&2; exit 1; }
egrep "^checking (for (DEPS|png|zlib|gzread|png_free|wmf)|whether)" $W/configure.log | sort -u | sed 12q || true
if gmake -k > $W/make.log 2>&1; then :; else
	perl -ne 'if ($e) { s/^\s+//; print "$f: $_"; $e = 0 } if (/^cc-\d+ c99: ERROR File = (\S+), Line = (\d+)/) { $f = "$1:$2"; $e = 1 }' $W/make.log | sort -u >&2
	tail -10 $W/make.log >&2
	exit 1
fi
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`"
perl -ne 'if ($w) { s/^\s+//; print "$c $_"; $w = 0 } if (/^(cc-\d+) c99: WARNING/) { $c = $1; $w = 1 }' $W/make.log |
	sort | uniq -c | sort -rn | sed 15q

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
# the programs: libtool cannot relink them against the staged library on
# IRIX, and installs them with the build directory in their run path;
# linked by hand with the objects of their makefile (GNUmakefile), and
# /usr/brimbelle/lib32 as the only run path
mvar () { sed -n "s/^$1 = //p" GNUmakefile | sed 's/\$(OBJEXT)/o/g; s/\$(EXEEXT)//g'; }
L="`$W/pkg-config --libs libgsf-1 gobject-2.0 glib-2.0` -lpng16 -lz -lm"
for p in wvWare wvRTF wvConvert wvVersion wvSummary; do
	# (wv-1.2.9 was made by an automake that writes wvWare_OBJECTS, not
	# am_wvWare_OBJECTS)
	o=`mvar ${p}_OBJECTS`
	[ -n "$o" ] || { echo "build.sh: no objects for $p" >&2; exit 1; }
	# and the getopt_long of wv (getopt.o, getopt1.o), which its makefile
	# adds to each program ($(GETOPT) in their LDADD): the C library of
	# IRIX has none
	case "`mvar ${p}_LDADD`" in
	*'$(GETOPT)'*) o="$o getopt1.o getopt.o" ;;
	esac
	c99 -n32 -mips4 -TARG:proc=r12000 -O2 -o $S$B/bin/$p $o \
		-L$S$B/lib32 -L$OV/lib32 -lwv $L -Wl,-rpath,$B/lib32
	/usr/bin/strip $S$B/bin/$p
done
cd $S$B
rm -f lib32/*.la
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
done > $W/elf.list
# (into a file: an exit in a pipe would only leave the pipe)
cut -c1-300 $W/elf.list
for f in `find . -type f -print`; do
	g=$f
	case "`file $f`" in
	*ELF*) cp $f $W/strip.tmp; /usr/bin/strip -f $W/strip.tmp; g=$W/strip.tmp ;;
	esac
	if /usr/bin/strings -a $g | egrep "/usr/(local|nekoware)|$D/" > $W/paths.txt; then
		echo "build.sh: $f:" >&2; sort -u $W/paths.txt | sed 5q >&2; exit 1
	fi
done
sh $D/tools/symcheck.sh $S $OV/lib32 > $W/sym.list ||
	{ echo "build.sh: symbols that no library defines:" >&2; cat $W/sym.list >&2; exit 1; }

# the staged programs on the staged library: two Word 97 documents of
# the test data of Apache POI to HTML (wvWare, with the configuration of
# the stage), and their summary (wvSummary), when they are in dl/:
# https://github.com/apache/poi/raw/trunk/test-data/document/SampleDoc.doc
# (27136 bytes, SHA-256 717585c0a88f20862c86220163dd03da87cd743970354c6b
# 29add32725f2e833) as dl/poi-SampleDoc.doc,
# https://github.com/apache/poi/raw/trunk/test-data/document/simple-table.doc
# (19456 bytes, SHA-256 67d7fe8e0555c16516354498a5935f24eeef90beb5efbf52
# 6f93a1d6c734da43) as dl/poi-simple-table.doc
mkdir -p $W/t
for f in SampleDoc simple-table; do
	T=$D/dl/poi-$f.doc
	if [ ! -f $T ]; then echo "no $T: not converted"; continue; fi
	(
	_RLDN32_ROOT=$S:$OVROOT:/
	export _RLDN32_ROOT
	$S$B/bin/wvSummary $T > $W/t/$f.sum 2>&1 || true
	$S$B/bin/wvWare -x $S$B/share/wv/wvHtml.xml -d $W/t $T > $W/t/$f.html 2> $W/t/$f.err
	) || { echo "build.sh: wvWare $f.doc failed" >&2; cat $W/t/$f.err >&2; exit 1; }
	echo "$f.doc: `wc -c < $W/t/$f.html | tr -d ' '` bytes of HTML;" \
		"`perl -0ne 's/<[^>]*>/ /g; s/&[a-z]+;/ /g; s/\s+/ /g; print substr($_, 0, 150)' $W/t/$f.html`"
	egrep -i 'title|author|word count|application' $W/t/$f.sum | sed 4q
	if [ -s $W/t/$f.err ]; then sed 3q $W/t/$f.err; fi
done

mkdir -p src/brim_wv
cp $D/dl/wv-$V.tar.gz src/brim_wv/
if [ -f $K/wv-$V-irix.patch ]; then cp $K/wv-$V-irix.patch src/brim_wv/; fi
cd $S
find . \( -type f -o -type l \) -print | sort | egrep -v '/include/'
echo "`find . -type f -print | egrep -c '/include/' || true` headers"
