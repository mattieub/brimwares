#!/bin/sh
# build.sh: build GOffice 0.10.63 (the document and chart library of
# Gnumeric: graphs, number formats, mathematics, GTK widgets) for
# brim_goffice with MIPSpro, brim_bash and brim_gmake, against brim_gtk3,
# brim_libgsf and brim_libxslt (installed or staged: tools/overlay.sh).
# Install it in stage/brim_goffice and check it; run its tests
# (gmake check).
# "build.sh again": go on in the tree of the last run.
set -e
V=0.10.63
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) write their temporary files in
# TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_goffice
S=$D/stage/brim_goffice
B=/usr/brimbelle
W=$D/build/goffice
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
PKG_CONFIG_PATH=$B/lib32/pkgconfig:$B/share/pkgconfig
export PKG_CONFIG_PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
OVERLAY="brim_libxslt brim_libgsf"
. $D/tools/overlay.sh
echo "overlay:$OVUSED"
F="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196,1189"

if [ "$1" = again ] && [ -f $W/goffice-$V/config.status ]; then
	cd $W/goffice-$V
else
rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/goffice-$V.tar.xz | tar xf -
cd goffice-$V
if [ -f $K/goffice-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/goffice-$V-irix.patch
fi
find . -name "*.orig" -print | xargs rm -f

# MIPSpro (c99), as brim_libgsf and brim_gtk3: goffice is C only (C99,
#   AC_PROG_CC_C99). The finders of tools/mipspro, run on 30/12, find
#   none of the constructs that MIPSpro refuses or compiles wrong (two
#   false hits of findemptyinit: the {} of GSF_CLASS_FULL is an empty
#   block of statements, not an initializer); no GNU escapes.
#   _Decimal64 is only used with --with-decimal64 (off by default).
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (GLib takes libpthread).
# -OPT:IEEE_NaN_inf=ON: comparisons with NaN and infinity as IEEE 754
#   says: GOffice computes with them (go_nan, go_pinf, the regressions).
# -diag_error 1035,1196,1189: #error, implicit declarations and unknown
#   escapes are errors.
# PKG_CONFIG: the gmodule-2.0.pc and gthread-2.0.pc of brim_glib give
#   -pthread (unknown to MIPSpro) and -Wl,--export-dynamic (unknown to
#   ld32): a pkg-config that drops both.
# --without-librsvg: GOffice wants librsvg 2.52 or later (the API of
#   librsvg in Rust); brim_librsvg is 2.40.21, the last one in C. The
#   SVG images kept in documents are then drawn by gdk-pixbuf (its
#   loader is brim_librsvg's); an SVG file is not opened as an image
#   (go_image_new_from_file).
# --without-long-double: the long double of IRIX is a pair of doubles,
#   not an IEEE type, and MIPSpro has no __uint128_t (configure would not
#   take it anyway); Gnumeric uses double.
# --with-lasem=no, no libspectre and libgs: no MathML equations, no EPS.
# --with-config-backend=gsettings: the settings of GOffice in GSettings
#   (goffice installs no schema: the programs that use it install their
#   own, compiled at their installation, as those of GTK).
# --disable-introspection: no gobject-introspection in brimbelle yet.
cat > $W/pkg-config <<'EOP'
#!/bin/sh
# pkg-config without -pthread (MIPSpro) and -Wl,--export-dynamic (ld32)
out=`pkg-config "$@"` || exit $?
[ -n "$out" ] && echo "$out" | sed 's/-pthread//g; s/-Wl,--export-dynamic//g'
exit 0
EOP
chmod 755 $W/pkg-config
PKG_CONFIG=$W/pkg-config \
CC="c99 -n32" CFLAGS="$F" CPPFLAGS="-I$B/include" \
LDFLAGS="-L$OV/lib32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --mandir=$B/share/man \
	--disable-static --disable-dependency-tracking --disable-silent-rules \
	--without-librsvg --without-long-double --with-lasem=no \
	--with-config-backend=gsettings --disable-introspection \
	> $W/configure.out 2>&1 || { tail -30 $W/configure.out >&2; exit 1; }
sed -n '/^Configuration/,$p' $W/configure.out | sed 30q
egrep '^#define (GOFFICE_WITH|HAVE_SINCOSL|GOFFICE_SUPPLIED)' goffice/goffice-features.h goffice/goffice-config.h 2>/dev/null || true
fi

# -k: every error of the build at once
if gmake -k > $W/make.log 2>&1; then :; else
	egrep 'cc-[0-9]+ c99: ERROR|Error [0-9]|ld32: ERROR' $W/make.log | sort | uniq -c >&2
	tail -10 $W/make.log >&2
	exit 1
fi
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`"
egrep 'cc-[0-9]+ c99: WARNING' $W/make.log | sed 's/.*\(cc-[0-9]*\).*/\1/' | sort | uniq -c || true

# the tests of GOffice: the C programs (test-math, test-format,
# test-dtoa...) and the Perl scripts (canvas and graphs without a
# display; those that need Xvfb are skipped, as those of valgrind).
# The Perl scripts begin with #!/usr/bin/perl, the perl 5.004 of IRIX:
# brim_perl instead (also tools/check-multipass, that t8000 runs: the
# perl of IRIX does not know its open with three arguments).
for f in tests/*.pl tools/check-multipass; do
	sed '1s|^#! */usr/bin/perl|#!/usr/brimbelle/bin/perl|' $f > $f.new
	cat $f.new > $f
	rm $f.new
done
# (-k: every test program that compiles is built and run, and the
# errors of MIPSpro, if any, all seen in one run)
if gmake -k check > $W/check.log 2>&1; then c=PASS; else c=FAIL; fi
echo "gmake check: $c"
egrep '^(PASS|FAIL|ERROR|SKIP|XFAIL|XPASS|# )' $W/check.log | sort | uniq -c | sort -rn | sed 30q || true
egrep '^(FAIL|ERROR)' $W/check.log | sed 20q || true
# (the build stops if a test fails: Gnumeric is built and tested on
# this stage)
[ $c = PASS ] || { echo "build.sh: gmake check failed" >&2; exit 1; }

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -30 $W/install.log >&2; exit 1; }
cd $S$B
find . -name "*.la" -print | xargs rm -f
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
# (into a file: an exit in a pipe would only leave the pipe)
for f in `find . -type f -print | sort`; do
	case "`file $f`" in *ELF*) ;; *) continue ;; esac
	echo "$f:" `elfdump -L $f | egrep 'SONAME|NEEDED|RPATH' | awk '{print $3}'`
	case "`elfdump -L $f | egrep RPATH || true`" in
	*build*|*stage*|*overlay*) echo "build.sh: $f: bad run path" >&2; exit 1 ;;
	esac
done > $W/elf.list
cut -c1-300 $W/elf.list
# no path of /usr/local, Nekoware or the build in the files; MIPSpro
# writes DWARF (the directory of each compilation) even without -g: the
# ELF files are checked as gendist ships them, stripped (strip -f)
for f in `find . -type f -print`; do
	g=$f
	case "`file $f`" in
	*ELF*) rm -f $W/strip.tmp; cp $f $W/strip.tmp; chmod u+w $W/strip.tmp
		/usr/bin/strip -f $W/strip.tmp; g=$W/strip.tmp ;;
	esac
	if /usr/bin/strings -a $g | egrep "/usr/(local|nekoware)|$D/" > $W/paths.txt; then
		echo "build.sh: $f:" >&2; sort -u $W/paths.txt | sed 5q >&2; exit 1
	fi
done
sh $D/tools/symcheck.sh $S $OV/lib32 > $W/sym.list ||
	{ echo "build.sh: symbols that no library defines:" >&2; cat $W/sym.list >&2; exit 1; }

# the staged library: a chart (a line plot and a pie of three values)
# drawn into a PNG and an SVG, number formats, the parsing of numbers and
# dates, and a regression (gotest.c)
mkdir -p $W/t
cd $W/t
# (the libgoffice-0.10.pc of the stage, for the flags of what it needs)
pc () { PKG_CONFIG_PATH=$S$B/lib32/pkgconfig:$PKG_CONFIG_PATH $W/pkg-config "$@"; }
c=`pc --cflags libgoffice-0.10` || { echo "build.sh: pkg-config libgoffice-0.10 failed" >&2; exit 1; }
# (--libs: the libraries that gotest calls itself; those of goffice are
# in its Requires.private)
l=`pc --libs libgoffice-0.10 gobject-2.0 glib-2.0 cairo | sed 's/-lgoffice-0\.10//'`
c99 -n32 -mips4 -O2 -D_SGI_MP_SOURCE $c \
	-I$S$B/include/libgoffice-0.10 -o gotest $K/gotest.c \
	-L$S$B/lib32 -L$OV/lib32 $l \
	-lgoffice-0.10 -Wl,-rpath,$B/lib32 > cc.out 2>&1 || { cat cc.out >&2; exit 1; }
(
_RLDN32_ROOT=$S:$OVROOT:/
export _RLDN32_ROOT
GOFFICE_PLUGINS=$S$B/lib32/goffice/$V/plugins
export GOFFICE_PLUGINS
./gotest $S$B/lib32/goffice/$V/plugins
) > gotest.out 2>&1 || { cat gotest.out >&2; exit 1; }
cat gotest.out
egrep '^all passed$' gotest.out > /dev/null || { echo "build.sh: gotest failed" >&2; exit 1; }

cd $S$B
mkdir -p src/brim_goffice
cp $D/dl/goffice-$V.tar.xz $K/gotest.c src/brim_goffice/
if [ -f $K/goffice-$V-irix.patch ]; then cp $K/goffice-$V-irix.patch src/brim_goffice/; fi
cd $S
find . \( -type f -o -type l \) -print | sort | egrep -v '/include/|/locale/|/gtk-doc/'
echo "`find . -type f -print | egrep -c '/include/' || true` headers, `find . -type f -print | egrep -c '/locale/' || true` translations"
