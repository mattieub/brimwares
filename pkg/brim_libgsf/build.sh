#!/bin/sh
# build.sh: build libgsf 1.14.62 (the structured file library of GNOME:
# OLE2/MS compound files, ZIP, the XML of the office formats; used by
# AbiWord, wv and Gnumeric) for brim_libgsf with MIPSpro, brim_bash and
# brim_gmake, against brim_glib, brim_libxml2, brim_zlib, brim_bzip2 and
# brim_gdk_pixbuf (the thumbnailer), and install it in stage/brim_libgsf.
# Runs its tests (gmake check).
set -e
V=1.14.62
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) and the tests write their temporary
# files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libgsf
S=$D/stage/brim_libgsf
B=/usr/brimbelle
W=$D/build/libgsf
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/libgsf-$V.tar.xz | tar xf -
cd libgsf-$V
if [ -f $K/libgsf-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/libgsf-$V-irix.patch
	find . -name '*.orig' -print | xargs rm -f
fi

# MIPSpro does not know the -pthread of gmodule-2.0.pc and gthread-2.0.pc
# (brim_glib): pkg-config is given through a wrapper that drops it (as
# brim_librsvg).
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
# -OPT:IEEE_NaN_inf=ON: comparisons with NaN and infinity as IEEE 754
#   says, as in every brimbelle library.
# LDFLAGS: the run path, for the tests of configure and for the
#   libraries (-Wl,: libtool takes a bare -rpath for its own).
# No GObject introspection, no gtk-doc.
CC="c99 -n32" CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196" \
CPPFLAGS="-I$B/include" LDFLAGS="-L$B/lib32 -Wl,-rpath,$B/lib32" \
PKG_CONFIG=$W/pkg-config \
bash ./configure --prefix=$B --libdir=$B/lib32 --disable-dependency-tracking \
	--enable-shared --disable-static --disable-introspection --disable-gtk-doc \
	--with-zlib=$B > $W/configure.log 2>&1 || { tail -30 $W/configure.log >&2; exit 1; }
egrep "^checking (for (BZ2|bz|gdk|GDK|zlib|LIBGSF|libxml)|for .*thumbnailer|whether)" $W/configure.log | sort -u | sed 15q || true
if gmake -k > $W/make.log 2>&1; then :; else
	perl -ne 'if ($e) { s/^\s+//; print "$f: $_"; $e = 0 } if (/^cc-\d+ c99: ERROR File = (\S+), Line = (\d+)/) { $f = "$1:$2"; $e = 1 }' $W/make.log | sort -u >&2
	tail -10 $W/make.log >&2
	exit 1
fi
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`"
perl -ne 'if ($w) { s/^\s+//; print "$c $_"; $w = 0 } if (/^(cc-\d+) c99: WARNING/) { $c = $1; $w = 1 }' $W/make.log |
	sort | uniq -c | sort -rn | sed 15q

# the tests: the Perl scripts of tests/ (ZIP, OLE2, the gsf program, iconv,
# CSV, compression; the valgrind ones are skipped) and the regression
# programs. LIBS=-lpthread: test-regress-deep-dirs calls pthread_create
# and pthread_join itself, which the makefile leaves to the C library (as
# on glibc); IRIX has them in libpthread only. The build stops if a test
# fails.
# The Perl scripts begin with #!/usr/bin/perl, the perl 5.004 of IRIX,
# which has no XML::Parser (LibGsfTest.pm uses it): brim_perl instead
# (with brim_perl_xml_parser).
for f in tests/*.pl; do
	sed '1s|^#!/usr/bin/perl|#!/usr/brimbelle/bin/perl|' $f > $f.new
	cat $f.new > $f
	rm $f.new
done
/usr/brimbelle/bin/perl -MXML::Parser -e 1 ||
	{ echo "build.sh: no XML::Parser in brim_perl (brim_perl_xml_parser)" >&2; exit 1; }
gmake check LIBS=-lpthread > $W/check.log 2>&1 && r=0 || r=$?
echo "gmake check: rc=$r"
egrep '^# (TOTAL|PASS|SKIP|XFAIL|FAIL|XPASS|ERROR):|^(FAIL|ERROR|XPASS|SKIP):' $W/check.log || tail -20 $W/check.log
[ $r = 0 ] || { tail -20 $W/check.log >&2; exit 1; }

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
# the programs: libtool cannot relink them against the staged library on
# IRIX, and installs them with the build directory in their run path;
# linked by hand with the objects and libraries of their Makefile, and
# /usr/brimbelle/lib32 as the only run path
mvar () { sed -n "s/^$2 = //p" $1/Makefile | sed 's/\$(OBJEXT)/o/g; s/\$(EXEEXT)//g'; }
L="`$W/pkg-config --libs gio-2.0 gobject-2.0 glib-2.0 libxml-2.0` -lbz2 -lz -lm"
for p in tools:gsf tools:gsf-vba-dump thumbnailer:gsf-office-thumbnailer; do
	d=`echo $p | sed 's/:.*//'`; n=`echo $p | sed 's/.*://'`
	[ -f $S$B/bin/$n ] || continue
	v=`echo $n | tr '-' '_'`
	o=`mvar $d "am_${v}_OBJECTS"`
	x=
	[ $n = gsf-office-thumbnailer ] && x=`$W/pkg-config --libs gdk-pixbuf-2.0`
	(cd $d && c99 -n32 -mips4 -TARG:proc=r12000 -O2 -o $S$B/bin/$n $o \
		-L$S$B/lib32 -lgsf-1 $x $L -Wl,-rpath,$B/lib32)
	/usr/bin/strip $S$B/bin/$n
done
cd $S$B
rm -f lib32/*.la
rm -rf share/gtk-doc share/doc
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
sh $D/tools/symcheck.sh $S > $W/sym.list ||
	{ echo "build.sh: symbols that no library defines:" >&2; cat $W/sym.list >&2; exit 1; }

# the staged gsf program on the staged library: a ZIP made by zip
# (brim_zip), listed and extracted by gsf
mkdir -p $W/t
cd $W/t
printf 'premier fichier\n' > a.txt
mkdir d
printf 'second\n' > d/b.txt
zip -q -r t.zip a.txt d
(
_RLDN32_ROOT=$S:/
export _RLDN32_ROOT
$S$B/bin/gsf list t.zip
$S$B/bin/gsf cat t.zip d/b.txt
) > $W/t/gsf.out 2>&1 || { cat $W/t/gsf.out >&2; exit 1; }
cat $W/t/gsf.out
egrep '^second$' $W/t/gsf.out > /dev/null || { echo "build.sh: gsf cat failed" >&2; exit 1; }

cd $S$B
mkdir -p src/brim_libgsf
cp $D/dl/libgsf-$V.tar.xz src/brim_libgsf/
if [ -f $K/libgsf-$V-irix.patch ]; then cp $K/libgsf-$V-irix.patch src/brim_libgsf/; fi
cd $S
find . \( -type f -o -type l \) -print | sort | egrep -v '/include/|/locale/'
echo "`find . -type f -print | egrep -c '/include/' || true` headers, `find . -type f -print | egrep -c '/locale/' || true` translations"
