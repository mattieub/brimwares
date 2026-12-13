#!/bin/sh
# build.sh: build tmux 3.8 for brim_tmux with brim_gcc, brim_bash and
# brim_gmake, against brim_ncurses, brim_libevent and brim_utf8proc, and
# install it in stage/brim_tmux.
# MIPSpro cannot build tmux: it refuses the anonymous unions of tmux.h
# (C11) and truncates the 64-bit enum constants of the key codes.
set -e
V=3.8
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_tmux
S=$D/stage/brim_tmux
B=/usr/brimbelle
W=$D/build/tmux
G=$B/gcc-4.7/bin/gcc
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/tmux-$V.tar.gz | tar xf -
cd tmux-$V
# Mattieu's port (forkpty with _getpty, XPG5 msghdr for imsg, asprintf,
# strsignal, no UTF-8 locale check, osdep-unknown.c with /proc/pinfo)
patch -p1 -s < $K/tmux-$V-irix.patch
# brimbelle: %zu/%zd -> %lu/%ld, which the IRIX printf, XPG5 included,
# knows (formats such as #{buffer_size}, and messages; size_t is 32-bit in
# n32); declarations of strsignal and xasprintf
patch -p1 -s < $K/tmux-$V-brim.patch
find . -name '*.orig' -print | xargs rm -f

CC="$G -mabi=n32 -mips4" CFLAGS="-O2 -mtune=r12000" \
LDFLAGS="-Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --enable-utf8proc --disable-dependency-tracking
# snprintf/vsnprintf: the XPG5 versions return the length needed with a
# short buffer; -lgen for basename/dirname; strsignal is not in libc
$G -mabi=n32 -mips4 -O2 -mtune=r12000 -c -o compat/strsignal-irix.o \
	compat/strsignal-irix.c
MK="CPPFLAGS=-Dsnprintf=_xpg5_snprintf -Dvsnprintf=_xpg5_vsnprintf"
LB="LIBS=compat/strsignal-irix.o -lgen -lxnet -L$B/lib32 -lutf8proc -lncursesw -levent_core -lm"
gmake "$MK" "$LB"

rm -rf $S
gmake install DESTDIR=$S "$MK" "$LB"
cd $S$B
strip bin/tmux
mkdir -p src/brim_tmux
cp $D/dl/tmux-$V.tar.gz $K/tmux-$V-irix.patch $K/tmux-$V-brim.patch \
	src/brim_tmux/
