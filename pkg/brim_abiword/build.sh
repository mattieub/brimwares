#!/bin/sh
# build.sh: build AbiWord 3.0.8 (word processor, GTK 3) for brim_abiword
# with gcc/g++ 9.5.0 (brim_gcc9: AbiWord 3 is C++11), brim_bash and
# brim_gmake, after the recipe of Fedora (abiword 3.0.8): its configure
# made again by autogen.sh (the release is a git tag, without configure)
# with brim_autoconf, brim_automake, brim_libtool and
# brim_autoconf_archive; against brim_gtk3, brim_librsvg, brim_libgsf,
# brim_wv, brim_libxslt, brim_enchant (Hunspell), brim_fribidi,
# brim_libjpeg, brim_libpng and brim_zlib (each installed, or its stage
# through tools/overlay.sh), and the headers of Boost 1.90.0 (only at
# build time: not shipped). Install it in stage/brim_abiword and check
# it: documents converted on the command line (abiword --to), and the
# window on $DISPLAY.
# "build.sh again": go on in the tree of the last run (gmake -k again).
set -e
V=3.0.8
BV=1_90_0
D=${BRIM:-$HOME/brimbelle}
# the compilers and the tests write their temporary files in TMPDIR:
# keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_abiword
S=$D/stage/brim_abiword
B=/usr/brimbelle
W=$D/build/abiword
T=$W/AbiWord-release-$V
# gcc and g++ of brim_gcc9; ar and nm are the GNU binutils of brim_gcc;
# tar: GNU tar (brim_tar), for the long names of Boost
PATH=$B/gcc-9/bin:$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
OVERLAY="brim_autoconf brim_automake brim_libtool brim_autoconf_archive brim_libxslt brim_libgsf brim_wv brim_hunspell brim_enchant brim_goffice"
. $D/tools/overlay.sh
# -fmacro-prefix-map: the asserts of Boost (BOOST_ASSERT, assert) write
# the __FILE__ of its headers into the libraries: boost-1_90_0/..., not
# the build directory where they are unpacked (and the sources:
# AbiWord-release-3.0.8/...)
F="-mabi=n32 -mips4 -mtune=r12000 -O2 -pipe -D_SGI_MP_SOURCE"
F="$F -fmacro-prefix-map=$D/build/boost/include=boost-$BV"
F="$F -fmacro-prefix-map=$T=AbiWord-release-$V"

# a pkg-config without -Wl,--export-dynamic (gmodule-2.0.pc), which ld32
# does not know (it warns; an IRIX program exports its symbols anyway)
mkdir -p $W
cat > $W/pkg-config <<'EOP'
#!/bin/sh
out=`/usr/brimbelle/bin/pkg-config "$@"` || exit $?
[ -n "$out" ] && echo "$out" | sed 's/-Wl,--export-dynamic//g'
exit 0
EOP
chmod 755 $W/pkg-config

# the staged autotools: their scripts name the installed paths of their
# files; these variables give them the overlay
case " $OVUSED " in
*" brim_autoconf "*)
	sed "s|$B/share/autoconf|$OV/share/autoconf|g" $OV/share/autoconf/autom4te.cfg > $W/autom4te.cfg
	AUTOM4TE=$OV/bin/autom4te
	autom4te_perllibdir=$OV/share/autoconf
	AC_MACRODIR=$OV/share/autoconf
	AUTOM4TE_CFG=$W/autom4te.cfg
	trailer_m4=$OV/share/autoconf/autoconf/trailer.m4
	export AUTOM4TE autom4te_perllibdir AC_MACRODIR AUTOM4TE_CFG trailer_m4
	;;
esac
case " $OVUSED " in
*" brim_automake "*)
	AUTOMAKE_LIBDIR=`echo $OV/share/automake-*`
	ACLOCAL_AUTOMAKE_DIR=`echo $OV/share/aclocal-*`
	PERL5LIB=$AUTOMAKE_LIBDIR
	export AUTOMAKE_LIBDIR ACLOCAL_AUTOMAKE_DIR PERL5LIB
	;;
esac
case " $OVUSED " in
*" brim_libtool "*)
	# libtoolize takes its files from $_lt_pkgdatadir/{build-aux,m4}
	rm -rf $W/ltdata
	mkdir -p $W/ltdata
	ln -s $OV/share/libtool/build-aux $W/ltdata/build-aux
	ln -s $OV/share/aclocal $W/ltdata/m4
	ln -s $OV/share/libtool $W/ltdata/libltdl
	_lt_pkgdatadir=$W/ltdata
	export _lt_pkgdatadir
	;;
esac
# aclocal: the macros of libtool, autoconf-archive (AX_CXX_COMPILE_STDCXX_11,
# AX_CHECK_COMPILE_FLAG...) and pkg-config, staged or installed
ACLOCAL_PATH=$OV/share/aclocal:$B/share/aclocal
export ACLOCAL_PATH
autoconf --version | sed 1q
automake --version | sed 1q
libtoolize --version | sed 1q

if [ "$1" = again ] && [ -f $T/config.status ]; then
	cd $T
else
rm -rf $T $W/abiword.log
mkdir -p $W
cd $W
bzip2 -dc $D/dl/AbiWord-release-$V.tar.bz2 | tar xf -
cd $T
if [ -f $K/abiword-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/abiword-$V-irix.patch
	find . -name '*.orig' -print | xargs rm -f
fi
# the headers of Boost (header-only parts: shared_ptr, bind, function,
# lexical_cast, format, algorithm/string...), unpacked once
if [ ! -f $D/build/boost/include/boost/version.hpp ]; then
	rm -rf $D/build/boost
	mkdir -p $D/build/boost/include
	(cd $D/build/boost && bzip2 -dc $D/dl/boost_$BV.tar.bz2 | tar xf - boost_$BV/boost &&
		mv boost_$BV/boost include/ && rmdir boost_$BV)
fi
grep 'define BOOST_LIB_VERSION' $D/build/boost/include/boost/version.hpp

# autogen.sh (autogen-common.sh, then autoreconf), without the -maxdepth
# of GNU find that the find of IRIX has not: the lists of plugins for
# configure.ac
find plugins -name Makefile.am -print | sort | sed 's|.am$||g' > plugin-makefiles.m4
(cd plugins && for d in *; do if [ -d $d ]; then echo $d; fi; done | xargs echo) > plugin-list.m4
for p in `cat plugin-list.m4`; do
	u=`echo $p | tr '[a-z]' '[A-Z]'`
	echo 'AM_CONDITIONAL(['$u'_BUILTIN], test "$enable_'$p'_builtin" = "yes")'
done > plugin-builtin.m4
find plugins -name plugin.m4 -print | sort | xargs cat > plugin-configure.m4
# (|| true: no plugin has other .m4 files, and a failing command in
# backquotes stops the sh of IRIX under set -e)
for f in `find ./plugins -name '*.m4' -print | grep -v 'plugin\.m4' || true`; do
	ln -sf $f
done
autoreconf --force --install > $W/autoreconf.log 2>&1 || { tail -20 $W/autoreconf.log >&2; exit 1; }
egrep -i 'warning|error' $W/autoreconf.log | sort | uniq -c | sed 15q || true

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   program.
# --enable-plugins: every plugin whose libraries are there (as Fedora);
#   --enable-clipart --enable-templates as Fedora; no introspection (not
#   in brimbelle yet), no gnome-vfs, Redland, libical, Champlain or
#   Evolution (not in brimbelle).
# --with-goffice: libabiword uses GOffice (brim_goffice), as Fedora,
#   instead of the part of it that AbiWord carries (goffice-bits), and
#   the goffice plugin (charts) is built.
# --enable-spell: the spelling, through Enchant 2 (brim_enchant: the
#   patch moves AbiWord from Enchant 1 to it); configure stops if it
#   is not found, where it would leave the spelling out in silence.
# --with-boost: the headers unpacked above.
# LDFLAGS: the overlay (packages not installed yet), the run path, for
#   the tests of configure and for the libraries (-Wl,: libtool takes a
#   bare -rpath for its own).
CC="gcc -mabi=n32" CXX="g++ -mabi=n32" CFLAGS="$F" CXXFLAGS="$F" \
CPPFLAGS="-I$B/include" LDFLAGS="-mabi=n32 -L$OV/lib32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
PKG_CONFIG=$W/pkg-config \
bash ./configure --prefix=$B --libdir=$B/lib32 --sysconfdir=$B/etc \
	--mandir=$B/share/man --disable-dependency-tracking --disable-static \
	--enable-shared --enable-plugins --enable-clipart --enable-templates \
	--disable-introspection --without-gnomevfs --without-redland \
	--without-evolution-data-server --without-champlain --without-libical \
	--with-goffice --enable-spell --with-boost=$D/build/boost \
	--disable-maintainer-mode \
	> $W/configure.log 2>&1 || { tail -30 $W/configure.log >&2; exit 1; }
egrep '^checking (for (boost|DEPS|PLUGIN|SPELL|enchant)|whether .* supports C\+\+11)|^configure: WARNING' $W/configure.log | sort -u | sed 20q || true
sed -n '/^Plugins/,$p' $W/configure.log | sed 30q
egrep '^(PLUGINS|ABIWORD_PLUGINS|SPELL_CFLAGS|ENABLE_SPELL) = |^#define (ENABLE_SPELL|HAVE_ENCHANT|ENABLE_PRINT)' Makefile config.h 2>/dev/null | cut -c1-300 || true
egrep '^#define ENABLE_SPELL 1' config.h > /dev/null || { echo "build.sh: no spelling in config.h" >&2; exit 1; }
egrep '^PLUGINS = .* goffice( |$)' Makefile > /dev/null || { echo "build.sh: no goffice plugin" >&2; exit 1; }
fi

# -k: every error of the build at once (a long build: some ten hours on
# the Octane)
echo "make: `date +%H:%M`"
if gmake -k > $W/make.log 2>&1; then :; else
	egrep 'error:|Error [0-9]|ld32: ERROR' $W/make.log | sort | uniq -c | sed 40q >&2
	tail -10 $W/make.log >&2
	exit 1
fi
echo "make done: `date +%H:%M`"
echo "warnings: `grep -c 'warning:' $W/make.log || true`"
grep 'warning:' $W/make.log | sed 's/.*warning: //' | sort | uniq -c | sort -rn | sed 15q

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
cd $S$B
find . -name '*.la' -print | xargs rm -f
# the program: libtool cannot relink it against the staged library on
# IRIX ("cannot relink 'abiword'") and installs its wrapper script
# instead; linked by hand as libtool links it in the build (the
# relink_command of the wrapper), /usr/brimbelle/lib32 as the only run
# path
rm -f bin/abiword
(cd $T/src && g++ -mabi=n32 -std=c++11 $F -o $S$B/bin/abiword \
	wp/main/gtk/abiword-UnixMain.o -L$S$B/lib32 -L$OV/lib32 -L$B/lib32 \
	-labiword-3.0 `sed -n 's/^DEPS_LIBS = //p' Makefile` -ljpeg \
	-Wl,-rpath,$B/lib32)
case "`file bin/abiword`" in
*ELF*) ;;
*) echo "build.sh: bin/abiword is not a program" >&2; exit 1 ;;
esac
ls lib32/abiword-3.0/plugins 2>/dev/null | egrep '\.so$' | sed 's/\.so$//' | xargs echo "plugins:"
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
done > $W/elf.list.full
# (into a file: an exit in a pipe would only leave the pipe)
cut -c1-300 $W/elf.list.full > $W/elf.list
egrep -v '/plugins/' $W/elf.list
echo "`egrep -c '/plugins/' $W/elf.list || true` plugins (ELF)"
# no path of /usr/local, Nekoware or the build in the files; the C++
# objects take in members of libstdc++.a (brim_gcc9 has no shared
# libstdc++) with their DWARF (the directories of the build of gcc): the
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
rm -f $W/strip.tmp
# the plugins take the symbols of AbiWord from libabiword
sh $D/tools/symcheck.sh $S > $W/sym.list ||
	{ echo "build.sh: symbols that no library defines:" >&2; sed 30q $W/sym.list >&2; exit 1; }

# the icon of the IRIX desktop (abiword.ftr, abiword.fti of mkfti.pl) and
# its link in the Applications page of the Icon Catalog, relative as
# those of IRIX
cd $S
mkdir -p usr/lib/filetype/install/iconlib
$B/bin/perl $K/mkfti.pl usr/lib/filetype/install/iconlib/abiword.fti
cp $K/abiword.ftr usr/lib/filetype/install/abiword.ftr
chmod 644 usr/lib/filetype/install/abiword.ftr usr/lib/filetype/install/iconlib/abiword.fti
mkdir -p usr/lib/desktop/iconcatalog/pages/C/Applications
ln -s ../../../../../../brimbelle/bin/abiword \
	usr/lib/desktop/iconcatalog/pages/C/Applications/AbiWord
[ -x $S$B/bin/abiword ] || { echo "build.sh: no bin/abiword for the Icon Catalog" >&2; exit 1; }
# the rule compiled by fftr, as the exit operation (make -u in
# /usr/lib/filetype) will: no error, no warning
R=$W/ftr
rm -rf $R
mkdir -p $R/install/iconlib $R/iconlib
cp /usr/lib/filetype/iconlib/generic.exec.open.fti /usr/lib/filetype/iconlib/generic.exec.closed.fti $R/iconlib/
cp $K/abiword.ftr $R/install/
cp usr/lib/filetype/install/iconlib/abiword.fti $R/install/iconlib/
if (cd $R/install && /usr/sbin/fftr abiword.ftr -o ../abiword.otr) > $W/fftr.out 2>&1; then :; else
	echo "build.sh: fftr:" >&2; cat $W/fftr.out >&2; exit 1
fi
if [ -s $W/fftr.out ]; then
	echo "build.sh: fftr:" >&2; cat $W/fftr.out >&2; exit 1
fi
echo "fftr: abiword.ftr ok (`egrep -c vertex usr/lib/filetype/install/iconlib/abiword.fti` vertices in the badge)"

# the tests on the stage: abitest.sh (documents converted on the command
# line; the window on $DISPLAY)
sh $K/abitest.sh $S

cd $S$B
mkdir -p src/brim_abiword
cp $D/dl/AbiWord-release-$V.tar.bz2 $K/abitest.sh $K/mkfti.pl $K/abiword.ftr src/brim_abiword/
if [ -f $K/abiword-$V-irix.patch ]; then cp $K/abiword-$V-irix.patch src/brim_abiword/; fi
cd $S
find . \( -type f -o -type l \) -print | sort | egrep -v '/(clipart|templates|strings|locale)/' | sed 80q
echo "`find . -type f -print | wc -l | tr -d ' '` files"
