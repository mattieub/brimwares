#!/bin/sh
# build.sh: build Enchant 2.8.22 (the spelling library of AbiWord,
# Gnumeric, GTK editors...: one interface over the spell checkers, here
# Hunspell) for brim_enchant with gcc/g++ 9.5.0 (brim_gcc9: the Hunspell
# provider is C++11), brim_bash and brim_gmake, against brim_hunspell
# (installed, or its stage through tools/overlay.sh) and brim_glib, and
# install it in stage/brim_enchant. Runs its tests (gmake check: the
# UnitTest++ suites of the library, built here against UnitTest++ 2.0.0,
# which is not shipped, and the tests of the programs), then enchtest.c
# on the stage: words checked by the Hunspell provider.
set -e
V=2.8.22
UV=2.0.0
D=${BRIM:-$HOME/brimbelle}
# the compilers and the tests write their temporary files in TMPDIR:
# keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_enchant
S=$D/stage/brim_enchant
B=/usr/brimbelle
W=$D/build/enchant
# gcc and g++ of brim_gcc9; ar and nm are the GNU binutils of brim_gcc
PATH=$B/gcc-9/bin:$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
OVERLAY="brim_hunspell"
. $D/tools/overlay.sh
F="-mabi=n32 -mips4 -mtune=r12000 -O2 -D_SGI_MP_SOURCE"

rm -rf $W
mkdir -p $W
cd $W
# UnitTest++, for the tests only: its sources compiled into a static
# library, with the pkg-config file that configure looks for
gzip -dc $D/dl/unittest-cpp-$UV.tar.gz | tar xf -
U=$W/utpp
mkdir -p $U/include $U/lib/pkgconfig
(
cd unittest-cpp-$UV
for f in UnitTest++/*.cpp UnitTest++/Posix/*.cpp; do
	g++ -mabi=n32 -O2 -I. -c $f -o $U/lib/`echo $f | tr / _ | sed 's/\.cpp$/.o/'`
done
find UnitTest++ -name '*.h' -print | cpio -pdm $U/include 2> /dev/null
)
$B/gcc-4.7/bin/ar rcs $U/lib/libUnitTest++.a $U/lib/*.o
cat > $U/lib/pkgconfig/UnitTest++.pc <<EOF
prefix=$U
Name: UnitTest++
Description: the tests of enchant (not shipped)
Version: $UV
Cflags: -I$U/include -I$U/include/UnitTest++
Libs: -L$U/lib -lUnitTest++
EOF

gzip -dc $D/dl/enchant-$V.tar.gz | tar xf -
cd enchant-$V
if [ -f $K/enchant-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/enchant-$V-irix.patch
	find . -name '*.orig' -print | xargs rm -f
fi

# a pkg-config without -Wl,--export-dynamic (gmodule-2.0.pc), which ld32
# does not know (it warns; an IRIX program exports its symbols anyway)
cat > $W/pkg-config <<'EOP'
#!/bin/sh
out=`/usr/brimbelle/bin/pkg-config "$@"` || exit $?
[ -n "$out" ] && echo "$out" | sed 's/-Wl,--export-dynamic//g'
exit 0
EOP
chmod 755 $W/pkg-config
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library.
# --enable-relocatable (as Arch): the tests need it (they move the
#   library and its providers to the build tree with
#   enchant_set_prefix_dir); without that call, the paths are those of
#   /usr/brimbelle (gnulib cannot find where a library was loaded from on
#   IRIX).
# --with-hunspell-dir (as Fedora): the dictionaries of brim_hunspell_fr
#   and the others, in share/hunspell.
# The other providers (Nuspell, Aspell, Hspell, Voikko) are not in
#   brimbelle; --disable-gcc-warnings: not the several hundred -W options
#   of gnulib's manywarnings.
# ac_cv_path_DOXYGEN: Doxygen (not in brimbelle) only makes the API
#   documentation of "make dist", but configure wants it.
# LDFLAGS: the overlay (hunspell not installed yet), the run path, for
#   the tests of configure and for the libraries (-Wl,: libtool takes a
#   bare -rpath for its own).
# MAKE=gmake: configure asks $MAKE (else make, that of IRIX) whether it
#   is GNU make; if not, the tests copy the library and the mock
#   providers to lib/ instead of lib32/, where enchant looks for them
#   (no test finds its provider).
CC="gcc -mabi=n32" CXX="g++ -mabi=n32" CFLAGS="$F" CXXFLAGS="$F" \
CPPFLAGS="-I$B/include" LDFLAGS="-mabi=n32 -L$OV/lib32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
PKG_CONFIG=$W/pkg-config PKG_CONFIG_PATH=$PKG_CONFIG_PATH:$U/lib/pkgconfig \
ac_cv_path_DOXYGEN=/usr/bin/true MAKE=gmake \
bash ./configure --prefix=$B --libdir=$B/lib32 --sysconfdir=$B/etc \
	--mandir=$B/share/man --disable-dependency-tracking --disable-static \
	--enable-relocatable --disable-gcc-warnings \
	--with-hunspell --with-hunspell-dir=$B/share/hunspell \
	--without-nuspell --without-aspell --without-hspell --without-voikko \
	> $W/configure.log 2>&1 || { tail -30 $W/configure.log >&2; exit 1; }
egrep "^checking (for (glib-2\.0|hunspell|UnitTest|valac)|whether .* supports C\+\+11|for native)" $W/configure.log | sort -u || true
sed -n '/^Providers/,$p' $W/configure.log
# (PKG_CHECK_MODULES prints the module: "checking for UnitTest++ >= 1.6... yes")
if egrep "^checking for UnitTest\+\+ .*\.\.\. yes" $W/configure.log > /dev/null; then :; else
	echo "build.sh: configure did not take UnitTest++" >&2; exit 1
fi
# groff, which neither IRIX nor brimbelle has: lib/ and src/ make the
# HTML versions of the man pages (enchant.html, enchant-2.html and
# enchant-lsmod-2.html, installed in share/doc/enchant) with
# "groff -mandoc -Thtml PAGE"; mandoc (brim_mandoc) makes them here
mkdir -p $W/bin
cat > $W/bin/groff <<'EOG'
#!/bin/sh
# groff -mandoc -Thtml PAGE (the only use of the makefiles of enchant)
for a in "$@"; do f=$a; done
exec /usr/brimbelle/bin/mandoc -Thtml "$f"
EOG
chmod 755 $W/bin/groff
PATH=$W/bin:$PATH
export PATH
if gmake -k > $W/make.log 2>&1; then :; else
	egrep 'error:|Error [0-9]' $W/make.log | sort | uniq -c >&2
	tail -10 $W/make.log >&2
	exit 1
fi
echo "warnings: `grep -c 'warning:' $W/make.log || true`"
grep 'warning:' $W/make.log | sed 's/.*warning: //' | sort | uniq -c | sort -rn | sed 10q

# the tests of the library (tests/: the UnitTest++ suites, with the mock
# providers, and the providers test); the build stops if one fails.
# Not program-tests/: each of its scripts installs enchant in a
# directory of its own (DESTDIR) and runs the enchant-2 installed there,
# which on IRIX is the wrapper script of libtool (libtool cannot relink
# the programs in a DESTDIR; they are linked by hand below), and they
# set LC_MESSAGES=C.UTF-8, which IRIX does not have. enchtest below
# checks the staged library and Hunspell provider; the staged enchant-2
# looks for its providers in /usr/brimbelle only (its relocation does
# not find the stage on IRIX), so only its -v is run here.
gmake -C tests check > $W/check.log 2>&1 && r=0 || r=$?
echo "gmake check (tests): rc=$r"
egrep '^# (TOTAL|PASS|SKIP|XFAIL|FAIL|XPASS|ERROR):|^(FAIL|ERROR|XPASS):' $W/check.log || tail -20 $W/check.log
[ $r = 0 ] || { tail -30 $W/check.log >&2; exit 1; }
for f in tests/*.log; do
	[ -f $f ] || continue
	echo "== $f"; egrep -i 'success|fail|error|tests? ' $f | sed 8q
done

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
# the programs: libtool cannot relink them against the staged library on
# IRIX, and installs them with the build directory in their run path;
# linked by hand with their objects and libraries (as gmake expands them
# in src/Makefile, the archives first as libtool puts them: ld32 does not
# go back to the libraries before an archive), and /usr/brimbelle/lib32
# as the only run path
mk () { printf 'brimpv:\n\t@echo $(BRIMV)\n' | (cd $1 && gmake -s -f Makefile -f - brimpv BRIMV="\$($2)"); }
for p in enchant-2 enchant-lsmod-2; do
	v=`echo $p | tr - _`
	o=`mk src am_${v}_OBJECTS`
	l=`mk src ${v}_LDADD | perl -pe 's{\S*libenchant-2\.la}{-L'$S$B'/lib32 -lenchant-2}g; s{(\S*/)?(\w+)\.la}{${1}.libs/$2.a}g' | perl -lane 'print join " ", (grep /\.a$/, @F), (grep !/\.a$/, @F)'`
	(cd src && gcc -mabi=n32 -O2 -o $S$B/bin/$p $o $l -L$B/lib32 -Wl,-rpath,$B/lib32)
	/usr/bin/strip $S$B/bin/$p
done
cd $S$B
find . -name '*.la' -print | xargs rm -f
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
# the lib/enchant.5 of the archive names the directories of its author
# (/home/rrt/.local/etc/enchant-2...): gmake makes it again from
# enchant.5.in, with those of brimbelle
if egrep "/home/" share/man/man5/enchant.5 > /dev/null; then
	echo "build.sh: enchant.5 names /home" >&2; exit 1
fi
egrep "/usr/brimbelle" share/man/man5/enchant.5 || true
# (libhunspell from its stage while brim_hunspell is not installed)
sh $D/tools/symcheck.sh $S $OV/lib32 > $W/sym.list ||
	{ echo "build.sh: symbols that no library defines:" >&2; cat $W/sym.list >&2; exit 1; }
# g++ 9 on IRIX has no __cxa_atexit: a destructor that a module leaves to
# atexit() runs after the module is unloaded (see enchtest below)
for f in lib32/enchant-2/*.so $OV/lib32/libhunspell-1.7.so* /usr/brimbelle/lib32/libhunspell-1.7.so*; do
	[ -f $f ] || continue
	echo "atexit in $f: `/usr/brimbelle/gcc-4.7/bin/nm -D $f | egrep -c ' U atexit$' || true`"
done

# enchtest (src/brim_enchant) on the stage: the staged library and its
# Hunspell provider (enchant_set_prefix_dir), a small dictionary in
# UTF-8 in the user directory of enchant ($XDG_CONFIG_HOME/enchant/
# hunspell); the broker freed (the provider unloaded) before exit
mkdir -p $W/t/cfg/enchant/hunspell
cd $W/t
printf 'SET UTF-8\nTRY esianrtolcdugmphbyfvkwzéèêàçô\n\nSFX S Y 1\nSFX S 0 s .\n' > cfg/enchant/hunspell/fr_FR.aff
printf '4\nété/S\nfenêtre/S\nchâteau\nça\n' > cfg/enchant/hunspell/fr_FR.dic
gcc -mabi=n32 -O2 -I$S$B/include/enchant-2 -o enchtest $K/enchtest.c \
	-L$S$B/lib32 -lenchant-2 -Wl,-rpath,$B/lib32
(
_RLDN32_ROOT=$S:$OVROOT:/
XDG_CONFIG_HOME=$W/t/cfg
export _RLDN32_ROOT XDG_CONFIG_HOME
./enchtest -p $S$B fr_FR été fenêtres châteaux chateau fenetre
echo "exit $?"
$S$B/bin/enchant-2 -v
) > ench.out 2>&1 || true
cat ench.out
egrep '^dict fr_FR: provider hunspell' ench.out > /dev/null &&
	egrep '^ok été$' ench.out > /dev/null && egrep '^ok fenêtres$' ench.out > /dev/null &&
	egrep '^bad châteaux' ench.out > /dev/null &&
	egrep '^bad chateau: château' ench.out > /dev/null &&
	egrep '^bad fenetre: fenêtre' ench.out > /dev/null &&
	egrep '^exit 0$' ench.out > /dev/null ||
	{ echo "build.sh: enchtest gave a wrong answer" >&2; exit 1; }
if [ -f core ]; then echo "build.sh: core" >&2; exit 1; fi

cd $S$B
mkdir -p src/brim_enchant
cp $D/dl/enchant-$V.tar.gz $K/enchtest.c src/brim_enchant/
if [ -f $K/enchant-$V-irix.patch ]; then cp $K/enchant-$V-irix.patch src/brim_enchant/; fi
cd $S
find . \( -type f -o -type l \) -print | sort
