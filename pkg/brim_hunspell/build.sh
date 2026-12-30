#!/bin/sh
# build.sh: build Hunspell 1.7.6 (the spelling library of LibreOffice,
# Firefox and enchant; and its programs hunspell, analyze, munch...) for
# brim_hunspell with gcc/g++ 9.5.0 (brim_gcc9: Hunspell is C++14, which
# MIPSpro and g++ 4.7 have not), brim_bash and brim_gmake, against
# brim_ncurses, brim_readline, brim_gettext and brim_libiconv, and
# install it in stage/brim_hunspell. Runs its tests (gmake check: about
# 130 dictionaries of the archive, each with its good and wrong words).
set -e
V=1.7.6
D=${BRIM:-$HOME/brimbelle}
# the compilers and the tests write their temporary files in TMPDIR:
# keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_hunspell
S=$D/stage/brim_hunspell
B=/usr/brimbelle
W=$D/build/hunspell
# gcc and g++ of brim_gcc9; ar and nm are the GNU binutils of brim_gcc
PATH=$B/gcc-9/bin:$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/hunspell-$V.tar.gz | tar xf -
cd hunspell-$V
if [ -f $K/hunspell-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/hunspell-$V-irix.patch
	find . -name '*.orig' -print | xargs rm -f
fi

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library.
# libstdc++: brim_gcc9 has only the static library: it goes into
#   libhunspell and into each program (as in brim_audacious).
# CPPFLAGS: the headers of brim_ncurses (include/ncursesw) for the
#   terminal interface of hunspell (--with-ui), and readline.
# LDFLAGS: the run path, for the tests of configure and for the library
#   (-Wl,: libtool takes a bare -rpath for its own).
# ac_cv_lib_*_tgetent=no: the terminal functions of readline are those
#   of brim_ncurses (libreadline needs libncursesw): not the libcurses of
#   IRIX, which configure finds first and adds to every link (libhunspell
#   included) for readline.
F="-mabi=n32 -mips4 -mtune=r12000 -O2 -D_SGI_MP_SOURCE"
CC="gcc -mabi=n32" CXX="g++ -mabi=n32" CFLAGS="$F" CXXFLAGS="$F" \
CPPFLAGS="-I$B/include/ncursesw -I$B/include" \
LDFLAGS="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
ac_cv_lib_tinfow_tgetent=no ac_cv_lib_tinfo_tgetent=no \
ac_cv_lib_curses_tgetent=no ac_cv_lib_termcap_tgetent=no \
bash ./configure --prefix=$B --libdir=$B/lib32 --disable-dependency-tracking \
	--enable-shared --disable-static --with-ui --with-readline \
	> $W/configure.log 2>&1 || { tail -30 $W/configure.log >&2; exit 1; }
egrep "^checking (for (tgetent|readline|libiconv|GNU gettext|ncurses|curses)|whether .* supports C\+\+14)" $W/configure.log | sort -u || true
if gmake -k > $W/make.log 2>&1; then :; else
	egrep 'error:' $W/make.log | sort | uniq -c >&2
	tail -10 $W/make.log >&2
	exit 1
fi
echo "warnings: `grep -c 'warning:' $W/make.log || true`"
grep 'warning:' $W/make.log | sed 's/.*warning: //' | sort | uniq -c | sort -rn | sed 10q

# the tests: each dictionary of tests/ with its good, wrong and suggested
# words, and the regression programs
# the tests are scripts for GNU systems: their grep -a (the grep of IRIX
# has no -a, and reads the files as text), mktemp and mktemp -d (IRIX has
# no mktemp command), env -u (the env of IRIX has no -u), and the $( ) of
# the #!/bin/sh scripts (the sh of IRIX knows it with _XPG=1)
mkdir -p $W/bin
cat > $W/bin/grep <<'EOG'
#!/bin/sh
case "$1" in -a) shift ;; esac
exec /usr/bin/grep "$@"
EOG
cat > $W/bin/mktemp <<'EOG'
#!/usr/brimbelle/bin/perl
use File::Temp qw(tempfile tempdir);
my $dir = $ENV{TMPDIR} || "/tmp";
if (@ARGV && $ARGV[0] eq "-d") { print tempdir("tmp.XXXXXXXXXX", DIR => $dir), "\n"; }
else { my ($fh, $n) = tempfile("tmp.XXXXXXXXXX", DIR => $dir); close $fh; print "$n\n"; }
EOG
cat > $W/bin/env <<'EOG'
#!/usr/brimbelle/bin/perl
while (@ARGV) {
	if ($ARGV[0] eq "-u") { shift @ARGV; delete $ENV{shift @ARGV}; }
	elsif ($ARGV[0] =~ /^([^=]+)=(.*)$/s) { $ENV{$1} = $2; shift @ARGV; }
	else { last; }
}
if (@ARGV) { exec { $ARGV[0] } @ARGV or die "env: $ARGV[0]: $!\n"; }
print "$_=$ENV{$_}\n" for sort keys %ENV;
EOG
chmod 755 $W/bin/grep $W/bin/mktemp $W/bin/env
(
_XPG=1
PATH=$W/bin:$PATH
export _XPG PATH
gmake check > $W/check.log 2>&1
) && r=0 || r=$?
echo "gmake check: rc=$r"
egrep '^# (TOTAL|PASS|SKIP|XFAIL|FAIL|XPASS|ERROR):|^(FAIL|ERROR|XPASS):' $W/check.log || tail -20 $W/check.log

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
# the programs: libtool cannot relink them against the staged library on
# IRIX, and installs them with the build directory in their run path;
# linked by hand with their objects and libraries (src/tools/Makefile),
# and /usr/brimbelle/lib32 as the only run path
mvar () { sed -n "s/^$1 = //p" src/tools/Makefile | sed 's/\$(OBJEXT)/o/g; s/\$(EXEEXT)//g'; }
LI="`mvar LIBINTL` `mvar LIBICONV`"
for p in analyze chmorph hunspell munch unmunch hzip hunzip; do
	o=`mvar am_${p}_OBJECTS`
	l=
	case $p in
	hunspell) l="../parsers/libparsers.a -lhunspell-1.7 $LI `mvar CURSESLIB` `mvar READLINELIB`" ;;
	chmorph) l="../parsers/libparsers.a -lhunspell-1.7" ;;
	analyze|hunzip) l="-lhunspell-1.7" ;;
	esac
	(cd src/tools && g++ -mabi=n32 -O2 -o $S$B/bin/$p $o -L$S$B/lib32 -L$B/lib32 $l \
		-Wl,-rpath,$B/lib32)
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
	# curses: brim_ncurses only (libncursesw), not the libcurses of IRIX
	if elfdump -L $f | egrep NEEDED | awk '{print $3}' | egrep '^libcurses\.so' > /dev/null; then
		echo "build.sh: $f needs the libcurses of IRIX" >&2; exit 1
	fi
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
sh $D/tools/symcheck.sh $S > $W/sym.list ||
	{ echo "build.sh: symbols that no library defines:" >&2; cat $W/sym.list >&2; exit 1; }
# a destructor registered by atexit() in the library (g++ 9 on IRIX has
# no __cxa_atexit): harmless while it is never unloaded (see enchant)
echo "atexit in libhunspell: `/usr/brimbelle/gcc-4.7/bin/nm -D lib32/libhunspell-1.7.so.* | egrep -c ' U atexit$' || true`"

# the staged hunspell on the staged library: a small dictionary in
# UTF-8 (French words, an affix rule), good and wrong words, suggestions
mkdir -p $W/t
cd $W/t
printf 'SET UTF-8\nTRY esianrtolcdugmphbyfvkwzéèêàçô\n\nSFX S Y 1\nSFX S 0 s .\n' > t.aff
printf '4\nété/S\nfenêtre/S\nchâteau\nça\n' > t.dic
printf 'été\nétés\nfenêtres\nchateau\nfenetre\nça\n' > words.txt
(
_RLDN32_ROOT=$S:/
export _RLDN32_ROOT
$S$B/bin/hunspell -v | sed 1q
$S$B/bin/hunspell -d $W/t/t -i UTF-8 -a < words.txt
) > hun.out 2>&1 || { cat hun.out >&2; exit 1; }
cat hun.out
# été, ça: good (*); étés, fenêtres: good through the S suffix (+ root);
# chateau: château suggested; fenetre: fenêtre suggested
[ `egrep -c '^[*+]' hun.out` = 4 ] && egrep '^& chateau .*: château' hun.out > /dev/null &&
	egrep '^& fenetre .*: fenêtre' hun.out > /dev/null ||
	{ echo "build.sh: hunspell gave a wrong answer" >&2; exit 1; }

cd $S$B
mkdir -p src/brim_hunspell
cp $D/dl/hunspell-$V.tar.gz src/brim_hunspell/
if [ -f $K/hunspell-$V-irix.patch ]; then cp $K/hunspell-$V-irix.patch src/brim_hunspell/; fi
cd $S
find . \( -type f -o -type l \) -print | sort | egrep -v '/include/|/locale/'
echo "`find . -type f -print | egrep -c '/include/' || true` headers, `find . -type f -print | egrep -c '/locale/' || true` translations"
