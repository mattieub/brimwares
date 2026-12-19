#!/bin/sh
# build.sh: build ncurses 6.6 (wide-character) for brim_ncurses with
# MIPSpro, brim_bash and brim_gmake, and install it in stage/brim_ncurses.
# CHECK=1 also runs the non-interactive checks (results in
# build/ncurses/check.log).
set -e
V=6.6
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_ncurses
S=$D/stage/brim_ncurses
B=/usr/brimbelle
W=$D/build/ncurses
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/ncurses-$V.tar.gz | tar xf -
cd ncurses-$V

# cc-3970 (pointer converted to an integer of the same size) is harmless
# in n32. -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
# library (any program may load it with libpthread; 6.6-1 used the global
# errno). The IRIX terminfo database is searched after brimbelle's.
# --disable-overwrite: the headers stay in include/ncursesw, so that
# programs built for the IRIX curses keep the IRIX <curses.h>.
# --with-shlib-version=abi: soname libncursesw.so.6 (IRIX default: none).
# --enable-symlinks: tic links terminfo aliases with symbolic links (inst
# would ship each hard link as a full copy).
CC=c99 CFLAGS="-n32 -mips4 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196 -woff 3970" \
LDFLAGS="-n32 -rpath $B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --with-shared \
	--enable-widec --without-cxx --without-cxx-binding --without-ada \
	--without-debug --without-tests --enable-pc-files \
	--with-pkg-config-libdir=$B/lib32/pkgconfig \
	--with-terminfo-dirs=$B/share/terminfo:/usr/share/lib/terminfo \
	--with-default-terminfo-dir=$B/share/terminfo \
	--disable-overwrite --with-versioned-syms=no --with-shlib-version=abi \
	--enable-symlinks
gmake

rm -rf $S
gmake install DESTDIR=$S
cd $S$B
# the .pc files and ncursesw6-config repeat LDFLAGS, whose -n32 and -rpath
# are MIPSpro spellings that gcc refuses: programs give their own rpath
for f in lib32/pkgconfig/*w.pc bin/ncursesw6-config; do
	sed "s| -n32 -rpath $B/lib32||" $f > $W/fix.tmp
	cat $W/fix.tmp > $f
done
rm -f $W/fix.tmp
# libncurses, ncurses.pc: names that configure scripts look for (tmux
# needs them to find tiparm); the same library, wide-character
for l in ncurses form menu panel; do
	ln -s lib${l}w.so lib32/lib$l.so
	ln -s lib${l}w.a lib32/lib$l.a
	ln -s ${l}w.pc lib32/pkgconfig/$l.pc
done
for f in bin/tic bin/infocmp bin/toe bin/tput bin/tset bin/clear bin/tabs; do
	/usr/bin/strip $f
done
mkdir -p src/brim_ncurses
cp $D/dl/ncurses-$V.tar.gz src/brim_ncurses/
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi

if [ -n "$CHECK" ]; then
	{
	LD_LIBRARYN32_PATH=$S$B/lib32; export LD_LIBRARYN32_PATH
	TERMINFO=$S$B/share/terminfo; export TERMINFO
	set -x
	bin/infocmp -V
	bin/toe | wc -l
	TERM=xterm-256color bin/tput colors
	TERM=xterm bin/tput cup 5 10 | od -c
	TERM=iris-ansi bin/tput clear | od -c
	bin/infocmp -1 xterm vt100 > /dev/null
	bin/infocmp -A /usr/share/lib/terminfo iris-ansi | head -5
	TERM=xterm bin/clear | od -c
	set +x
	} > $W/check.log 2>&1
	cat $W/check.log
fi
