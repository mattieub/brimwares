#!/bin/sh
# build.sh: build Audacious 4.6.2 (the core: the player, libaudcore,
# libaudgui, libaudtag) for brim_audacious with Meson (brim_meson), samu
# (brim_samurai) and gcc 9.5.0 (brim_gcc9): Audacious is C++17, which
# MIPSpro does not know. GTK 3 interface (brim_gtk3), no Qt, no D-Bus.
# The plugins (input, output, interfaces) are brim_audacious_plugins.
# Install it in stage/brim_audacious and check it.
set -e
V=4.6.2
D=${BRIM:-$HOME/brimbelle}
# the compilers write their temporary files in TMPDIR: keep them out of
# /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_audacious
S=$D/stage/brim_audacious
B=/usr/brimbelle
W=$D/build/audacious
# gcc of brim_gcc9; ar is the GNU ar of brim_gcc (gcc-ar of GCC 9 needs
# the LTO plugin, which brim_gcc9 has not)
PATH=$B/gcc-9/bin:$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

# "build.sh again": build again in the tree of the last run, after a
# change of the IRIX patch, rather than from the start: the sources are
# unpacked and patched again aside, and only the files that differ
# replace those of the build tree, so that samu builds again only what
# depends on them; the rest (install, checks) is the same
A=
[ "$1" = again ] && A=1
if [ -n "$A" ]; then
	if [ ! -f $W/setup.log ] || [ ! -d $W/audacious-$V/_build ]; then
		echo "build.sh: again: no build tree" >&2; exit 1
	fi
	rm -rf $W/fresh
	mkdir $W/fresh
	cd $W/fresh
	bzip2 -dc $D/dl/audacious-$V.tar.bz2 | tar xf -
	cd audacious-$V
	/usr/sbin/patch -p1 -s < $K/audacious-$V-irix.patch
	find . -name "*.orig" -print | xargs rm -f
	if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi
	for f in `find . -type f -print`; do
		if cmp -s $f $W/audacious-$V/$f; then :; else
			echo "build.sh: again: $f"
			mkdir -p `dirname $W/audacious-$V/$f`
			cp $f $W/audacious-$V/$f
		fi
	done
	cd $W/audacious-$V
	rm -rf $W/fresh
else
rm -rf $W
mkdir -p $W
cd $W
bzip2 -dc $D/dl/audacious-$V.tar.bz2 | tar xf -
cd audacious-$V
# The IRIX patch: the stdio.h of IRIX defines feof() as a macro, in C++
# too; libaudcore/vfs.h #undefs it before VFSFile::feof(), but on IRIX
# stdio.h may come after (inttypes.h includes wchar.h, which includes
# stdio.h): vfs.h includes stdio.h first. IRIX has no MAP_ANON:
# libaudcore/stringbuf.cc maps /dev/zero, privately, for its stacks.
# The fenv.h of IRIX has no extern "C" (g++ would call fesetround()
# by a mangled name): libaudcore/audio.cc includes it in extern "C".
# libc has no __cxa_atexit, so gcc registers the destructors of
# function-local statics with atexit(): libaudcore/plugin-load.cc keeps
# the plugins mapped until exit() (closed, exit() called into unmapped
# memory: SIGSEGV after the GTK interface quit).
/usr/sbin/patch -p1 -s < $K/audacious-$V-irix.patch
find . -name "*.orig" -print | xargs rm -f

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library.
# -I$B/include: gcc 9 does not look in /usr/brimbelle/include by itself,
#   and Meson finds libintl (brim_gettext) only with it: without it, no
#   translations.
# -Doptimization=2: the release buildtype would be -O3.
# -Ddbus=false: no session bus on IRIX (audtool needs it, and is not
#   built). -Dqt=false: no Qt in brimbelle.
F="-mabi=n32 -mips4 -mtune=r12000 -D_SGI_MP_SOURCE -I$B/include"
CC=gcc CXX=g++ AR=$B/gcc-4.7/bin/ar CFLAGS="$F" CXXFLAGS="$F" \
LDFLAGS="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
meson setup --prefix=$B --libdir=lib32 --wrap-mode=nodownload \
	-Doptimization=2 -Ddebug=false -Db_colorout=never \
	-Ddbus=false -Dqt=false -Dgtk=true -Dlibarchive=false \
	"-Dbuildstamp=brimbelle $V-1" \
	_build > $W/setup.log 2>&1 || { tail -30 $W/setup.log >&2; exit 1; }
egrep "Run-time dependency|compiler for" $W/setup.log || true
egrep "Run-time dependency intl found: YES" $W/setup.log > /dev/null ||
	{ echo "build.sh: libintl not found (no translations)" >&2; exit 1; }
fi
meson compile -C _build > $W/make.log 2>&1 || { tail -40 $W/make.log >&2; exit 1; }
echo "warnings: `grep -c 'warning:' $W/make.log || true`"

rm -rf $S
meson install -C _build --destdir $S > $W/install.log 2>&1 ||
	{ tail -30 $W/install.log >&2; exit 1; }
cd $S$B
# audtool, the remote control, is built only with D-Bus; the AppStream
# file (share/metainfo): nothing reads it on IRIX
rm -f share/man/man1/audtool.1
rm -rf share/metainfo
file bin/* lib32/lib*.so.*.*
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in bin/* lib32/lib*.so.*.*; do
	case "`file $f`" in *ELF*) ;; *) continue ;; esac
	echo "$f:" `elfdump -L $f | egrep 'SONAME|NEEDED|RPATH' | awk '{print $3}'`
	case "`elfdump -L $f | egrep RPATH || true`" in
	*build*|*stage*|*overlay*|*gcc-*) echo "build.sh: $f: bad run path" >&2; exit 1 ;;
	*$B/lib32*) ;;
	*) echo "build.sh: $f: no RPATH $B/lib32" >&2; exit 1 ;;
	esac
done
# symbols that no library defines: a C function declared without
# extern "C" (the fenv.h of IRIX) links all the same, as a C++ name, and
# rld refuses audacious when it starts
sh $D/tools/symcheck.sh $S > $W/sym.list ||
	{ echo "build.sh: symbols that no library defines:" >&2; cat $W/sym.list >&2; exit 1; }
_RLDN32_ROOT=$S:/ bin/audacious --version

# the icon of the IRIX desktop (audacious.ftr, audacious.fti of
# mkfti.pl) and its links in the Icon Catalog (Applications and
# MediaTools pages), relative as those of IRIX
cd $S
mkdir -p usr/lib/filetype/install/iconlib
perl $K/mkfti.pl usr/lib/filetype/install/iconlib/audacious.fti
cp $K/audacious.ftr usr/lib/filetype/install/audacious.ftr
chmod 644 usr/lib/filetype/install/audacious.ftr usr/lib/filetype/install/iconlib/audacious.fti
for p in Applications MediaTools; do
	mkdir -p usr/lib/desktop/iconcatalog/pages/C/$p
	ln -s ../../../../../../brimbelle/bin/audacious \
		usr/lib/desktop/iconcatalog/pages/C/$p/Audacious
done
# the rule compiled by fftr, as the exit operation (make -u in
# /usr/lib/filetype) will: no error, no warning
T=$W/ftr
rm -rf $T
mkdir -p $T/install/iconlib $T/iconlib
cp /usr/lib/filetype/iconlib/generic.exec.open.fti /usr/lib/filetype/iconlib/generic.exec.closed.fti $T/iconlib/
cp $K/audacious.ftr $T/install/
cp usr/lib/filetype/install/iconlib/audacious.fti $T/install/iconlib/
if (cd $T/install && /usr/sbin/fftr audacious.ftr -o ../audacious.otr) > $W/fftr.out 2>&1; then :; else
	echo "build.sh: fftr:" >&2; cat $W/fftr.out >&2; exit 1
fi
if [ -s $W/fftr.out ]; then
	echo "build.sh: fftr:" >&2; cat $W/fftr.out >&2; exit 1
fi
echo "fftr: audacious.ftr ok (`egrep -c vertex usr/lib/filetype/install/iconlib/audacious.fti` vertices in the badge)"

cd $S$B
mkdir -p src/brim_audacious
cp $D/dl/audacious-$V.tar.bz2 $K/audacious-$V-irix.patch $K/mkfti.pl src/brim_audacious/
