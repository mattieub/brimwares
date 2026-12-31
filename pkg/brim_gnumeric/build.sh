#!/bin/sh
# build.sh: build Gnumeric 1.12.63 (the spreadsheet of GNOME, with
# ssconvert, ssindex, ssgrep, ssdiff) for brim_gnumeric with MIPSpro,
# brim_bash and brim_gmake, against brim_goffice, brim_libgsf and
# brim_gtk3 (brim_libxslt: the pkg-config file of GOffice names it);
# intltool (brim_intltool, with the Perl modules of
# brim_perl_xml_parser) puts the translations into its desktop and XML
# files. The packages not installed yet are taken from their stage
# (tools/overlay.sh, tools/perlstage.sh). Install it in
# stage/brim_gnumeric and check it; run its tests (gmake check: about
# 200 Perl scripts that compute and convert sheets with ssconvert,
# sstest...) unless NOCHECK is set.
# "build.sh again": go on in the tree of the last run; with
# CHECK=recheck, only the tests that failed in it are run again.
set -e
V=1.12.63
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) write their temporary files in
# TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_gnumeric
S=$D/stage/brim_gnumeric
B=/usr/brimbelle
W=$D/build/gnumeric
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
PKG_CONFIG_PATH=$B/lib32/pkgconfig:$B/share/pkgconfig
export PKG_CONFIG_PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
OVERLAY="brim_libxslt brim_libgsf brim_goffice brim_intltool"
. $D/tools/overlay.sh
echo "overlay:$OVUSED"
PERLSTAGE="brim_perl_class_inspector:Class::Inspector
	brim_perl_file_sharedir:File::ShareDir
	brim_perl_xml_parser:XML::Parser"
. $D/tools/perlstage.sh
F="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196,1189"
# the translations of the help (de, es, sv) are made by itstool, which
# brimbelle has not (it needs the Python bindings of libxml2): the help
# in English only
MK="HELP_LINGUAS="

if [ "$1" = again ] && [ -f $W/gnumeric-$V/config.status ]; then
	cd $W/gnumeric-$V
else
rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/gnumeric-$V.tar.xz | tar xf -
cd gnumeric-$V
if [ -f $K/gnumeric-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/gnumeric-$V-irix.patch
fi
find . -name "*.orig" -print | xargs rm -f

# MIPSpro (c99), as brim_goffice: Gnumeric is C only. The finders of
#   tools/mipspro, run on 30/12, find none of the constructs that
#   MIPSpro refuses or compiles wrong; no GNU escapes. They do not look
#   for what the first build stopped on (see the patch): a statement
#   expression of gcc, __builtin_ctzll, NAN in a static initializer,
#   the qexp macro of <math.h>, NULL returned as a pointer, an inline
#   function of external linkage that calls a static one.
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   program (GLib takes libpthread).
# -OPT:IEEE_NaN_inf=ON: comparisons with NaN and infinity as IEEE 754
#   says: the functions of Gnumeric compute with them.
# -diag_error 1035,1196,1189: #error, implicit declarations and unknown
#   escapes are errors.
# PKG_CONFIG: a pkg-config without the -pthread and
#   -Wl,--export-dynamic of the gmodule-2.0.pc of brim_glib (see
#   brim_goffice).
# ITSTOOL=false: configure (the yelp macros) requires itstool; nothing
#   runs it with HELP_LINGUAS empty (and a rule that did would fail).
# --without-perl, --without-python: no plugin loaders for Perl (brim_perl
#   has only a static libperl.a) nor Python (pygobject); --without-gda,
#   --without-psiconv, --without-paradox: no libgda, psiconv, pxlib.
# --disable-introspection: no gobject-introspection in brimbelle yet.
# --without-long-double: as brim_goffice (Gnumeric computes in double).
# --with-goffice-plugins-dir: the component of GOffice (a sheet of
#   Gnumeric in a document of GOffice) goes where GOffice looks for
#   those of other packages; configure takes it from libgoffice-0.10.pc,
#   whose paths are those of the overlay when GOffice comes from it.
# LIBS=-lm: configure adds -lm only where lgamma_r is in libm (GNU/Linux;
#   the libm of IRIX has none, Gnumeric supplies its own), and sstest
#   calls exp, expm1, floor and log1p itself (ld32 does not take them
#   from the libm that libspreadsheet needs).
cat > $W/pkg-config <<'EOP'
#!/bin/sh
# pkg-config without -pthread (MIPSpro) and -Wl,--export-dynamic (ld32)
out=`pkg-config "$@"` || exit $?
[ -n "$out" ] && echo "$out" | sed 's/-pthread//g; s/-Wl,--export-dynamic//g'
exit 0
EOP
chmod 755 $W/pkg-config
PKG_CONFIG=$W/pkg-config ITSTOOL=false LIBS=-lm \
CC="c99 -n32" CFLAGS="$F" CPPFLAGS="-I$B/include" \
LDFLAGS="-L$OV/lib32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --mandir=$B/share/man \
	--disable-static --disable-dependency-tracking --disable-silent-rules \
	--without-perl --without-python --without-gda --without-psiconv \
	--without-paradox --disable-introspection --without-long-double \
	--with-goffice-plugins-dir=$B/lib32/goffice/0.10/plugins \
	> $W/configure.out 2>&1 || { tail -30 $W/configure.out >&2; exit 1; }
sed -n '/^Configuration/,$p' $W/configure.out | sed 40q
fi

# -k: every error of the build at once
if gmake -k $MK > $W/make.log 2>&1; then :; else
	egrep 'cc-[0-9]+ c99: ERROR|Error [0-9]|ld32: ERROR' $W/make.log | sort | uniq -c >&2
	tail -10 $W/make.log >&2
	exit 1
fi
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`"
egrep 'cc-[0-9]+ c99: WARNING' $W/make.log | sed 's/.*\(cc-[0-9]*\).*/\1/' | sort | uniq -c || true

if [ -z "$NOCHECK" ]; then
	# the Perl scripts of test/ begin with #!/usr/bin/perl, the perl 5.004
	# of IRIX: brim_perl instead (those of valgrind are skipped)
	for f in test/*.pl; do
		sed '1s|^#!/usr/bin/perl|#!/usr/brimbelle/bin/perl|' $f > $f.new
		cat $f.new > $f
		rm $f.new
	done
	# the settings schemas of Gnumeric, compiled for the tests: GOffice
	# keeps the settings in GSettings, and without the schemas of
	# Gnumeric (the tests expect them installed) go_conf_add_monitor
	# fails, which the tests make fatal (G_DEBUG=fatal_criticals); the
	# memory backend writes nothing in $HOME
	rm -rf $W/schemas
	mkdir -p $W/schemas
	cp schemas/*.gschema.xml $W/schemas/
	$B/bin/glib-compile-schemas $W/schemas
	# (CHECK=recheck: test/ only, where all the tests are: the Makefile
	# at the top has no recheck)
	T=check
	if [ "$CHECK" = recheck ]; then T="-C test recheck"; fi
	# _RLDN32_ROOT: the libraries of the overlay (from their stage)
	# before those installed, as Gnumeric will be installed with them
	# (rld reads the run path, /usr/brimbelle/lib32, before
	# LD_LIBRARYN32_PATH)
	if _RLDN32_ROOT=$OVROOT:/ \
	    GSETTINGS_SCHEMA_DIR=$W/schemas GSETTINGS_BACKEND=memory \
	    gmake $T $MK > $W/check.log 2>&1; then c=PASS; else c=FAIL; fi
	echo "gmake check: $c"
	egrep '^(PASS|FAIL|ERROR|SKIP|XFAIL|XPASS|# )' $W/check.log | sed 's/:.*//' | sort | uniq -c | sort -rn || true
	egrep '^(FAIL|ERROR)' $W/check.log | sed 40q || true
	[ $c = PASS ] || { echo "build.sh: gmake check failed" >&2; exit 1; }
fi

rm -rf $S
gmake install DESTDIR=$S $MK > $W/install.log 2>&1 || { tail -30 $W/install.log >&2; exit 1; }
# nothing out of /usr/brimbelle and the desktop of IRIX (a path of the
# overlay taken from a pkg-config file would put it under $D)
for f in `cd $S && find . \( -type f -o -type l \) -print`; do
	case $f in
	./usr/brimbelle/*|./usr/lib/filetype/*|./usr/lib/desktop/*) ;;
	*) echo "build.sh: $f: out of /usr/brimbelle" >&2; exit 1 ;;
	esac
done
cd $S$B
find . -name "*.la" -print | xargs rm -f
# libtool cannot relink the programs against libspreadsheet in DESTDIR
# on IRIX ("cannot relink"): it installed its wrapper scripts. Each
# wrapper holds the relink command, with /usr/brimbelle/lib32 as the
# only run path: run against the staged library (as brim_gettext).
# (bin/gnumeric is a link to gnumeric-1.12.63)
for f in bin/*; do
	if [ -h $f ]; then continue; fi
	grep "temporary wrapper script for" $f > /dev/null || continue
	relink_command=
	eval "`sed -n '/^relink_command=/p' $f`"
	if [ -z "$relink_command" ]; then echo "build.sh: $f: no relink command" >&2; exit 1; fi
	relink_command=`echo "$relink_command" | sed "s|@OUTPUT@|$S$B/$f.new|; s| -L$B/lib32 | -L$S$B/lib32 -L$B/lib32 |"`
	eval "$relink_command"
	mv $f.new $f
	chmod 755 $f
	/usr/bin/strip $f
	echo "build.sh: $f linked again"
done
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
egrep -v '/plugins/' $W/elf.list | cut -c1-300
echo "`egrep -c '/plugins/' $W/elf.list || true` plugins (ELF)"
# no path of /usr/local, Nekoware or the build in the files; MIPSpro
# writes DWARF (the directory of each compilation) even without -g: the
# ELF files are checked as gendist ships them, stripped (strip -f)
for f in `find . -type f -print`; do
	# the manual names a Python of /usr/local in its text (for the Python
	# plugins, not built here: brim_gnumeric.stray for mkdist)
	case $f in ./share/help/C/gnumeric/extending-python.xml) continue ;; esac
	g=$f
	case "`file $f`" in
	*ELF*) rm -f $W/strip.tmp; cp $f $W/strip.tmp; chmod u+w $W/strip.tmp
		/usr/bin/strip -f $W/strip.tmp; g=$W/strip.tmp ;;
	esac
	if /usr/bin/strings -a $g | egrep "/usr/(local|nekoware)|$D/" > $W/paths.txt; then
		echo "build.sh: $f:" >&2; sort -u $W/paths.txt | sed 5q >&2; exit 1
	fi
done
# the plugins of Gnumeric take the symbols of libspreadsheet (and of the
# libraries it needs) from the process that loads them: rld resolves a
# module against every object of the process
sh $D/tools/symcheck.sh $S $OV/lib32 > $W/sym.list || true
for f in `ls $S$B/lib32/libspreadsheet-*.so`; do
	echo $f
	elfdump -Dl $f | awk '/^\[[0-9]+\]/ { for (i = 1; i <= NF; i++) if ($i ~ /\.so/) { print $i; break } }'
done | while read f; do
	case $f in
	/*) ;;
	*) if [ -f $OV/lib32/$f ]; then f=$OV/lib32/$f; elif [ -f $B/lib32/$f ]; then f=$B/lib32/$f; else f=/usr/lib32/$f; fi ;;
	esac
	/usr/brimbelle/gcc-4.7/bin/nm -D --defined-only $f | awk 'NF >= 3 { print $NF }'
done | sort -u > $W/spreadsheet.syms
perl -e 'open my $s, "<", shift or die; my %s = map { chomp; ($_, 1) } <$s>;
	while (<>) { my ($f, $y) = /^(\S+): (\S+)/; print unless $f =~ m{/plugins/} && $y && $s{$y} }' \
	$W/spreadsheet.syms $W/sym.list > $W/sym2.list
if [ -s $W/sym2.list ]; then
	echo "build.sh: symbols that no library defines:" >&2; cat $W/sym2.list >&2; exit 1
fi
echo "symbols: `wc -l < $W/sym.list | tr -d ' '` of the plugins defined by libspreadsheet and its libraries"

# the icon of the IRIX desktop (gnumeric.ftr, gnumeric.fti of mkfti.pl) and
# its link in the Applications page of the Icon Catalog, relative as
# those of IRIX
cd $S
mkdir -p usr/lib/filetype/install/iconlib
$B/bin/perl $K/mkfti.pl usr/lib/filetype/install/iconlib/gnumeric.fti
cp $K/gnumeric.ftr usr/lib/filetype/install/gnumeric.ftr
chmod 644 usr/lib/filetype/install/gnumeric.ftr usr/lib/filetype/install/iconlib/gnumeric.fti
mkdir -p usr/lib/desktop/iconcatalog/pages/C/Applications
ln -s ../../../../../../brimbelle/bin/gnumeric \
	usr/lib/desktop/iconcatalog/pages/C/Applications/Gnumeric
[ -x $S$B/bin/gnumeric ] || { echo "build.sh: no bin/gnumeric for the Icon Catalog" >&2; exit 1; }
# the rule compiled by fftr, as the exit operation (make -u in
# /usr/lib/filetype) will: no error, no warning
R=$W/ftr
rm -rf $R
mkdir -p $R/install/iconlib $R/iconlib
cp /usr/lib/filetype/iconlib/generic.exec.open.fti /usr/lib/filetype/iconlib/generic.exec.closed.fti $R/iconlib/
cp $K/gnumeric.ftr $R/install/
cp usr/lib/filetype/install/iconlib/gnumeric.fti $R/install/iconlib/
if (cd $R/install && /usr/sbin/fftr gnumeric.ftr -o ../gnumeric.otr) > $W/fftr.out 2>&1; then :; else
	echo "build.sh: fftr:" >&2; cat $W/fftr.out >&2; exit 1
fi
if [ -s $W/fftr.out ]; then
	echo "build.sh: fftr:" >&2; cat $W/fftr.out >&2; exit 1
fi
echo "fftr: gnumeric.ftr ok (`egrep -c vertex usr/lib/filetype/install/iconlib/gnumeric.fti` vertices in the badge)"

# the staged ssconvert: a sheet in CSV with formulas recalculated and
# written as Gnumeric, ODS, XLSX and XLS, each read back to CSV (sstest.sh)
sh $K/sstest.sh $S$B/bin/ssconvert

cd $S$B
mkdir -p src/brim_gnumeric
cp $D/dl/gnumeric-$V.tar.xz $K/sstest.sh $K/mkfti.pl $K/gnumeric.ftr src/brim_gnumeric/
if [ -f $K/gnumeric-$V-irix.patch ]; then cp $K/gnumeric-$V-irix.patch src/brim_gnumeric/; fi
cd $S
find . \( -type f -o -type l \) -print | sort | egrep -v '/include/|/locale/|/help/|/plugins/|/share/gnumeric/'
echo "`find . -type f -print | egrep -c '/include/' || true` headers, `find . -type f -print | egrep -c '/locale/' || true` translations, `find . -type f -print | egrep -c '/plugins/' || true` plugin files, `find . -type f -print | egrep -c '/share/gnumeric/' || true` data files"
