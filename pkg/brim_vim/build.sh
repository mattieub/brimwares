#!/bin/sh
# build.sh: build vim 9.2.1421 for brim_vim with MIPSpro c99 and
# brim_gmake, against brim_ncurses, brim_libiconv and the X11 of IRIX
# (clipboard), and install it in stage/brim_vim.
# CHECK=1 also runs the test suite (results in build/vim/test.log).
set -e
V=9.2.1421
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) and the tests (vim's temporary
# files) write in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_vim
S=$D/stage/brim_vim
B=/usr/brimbelle
W=$D/build/vim
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc:/usr/bin/X11
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/vim-$V.tar.gz | tar xf -
cd vim-$V
# The IRIX patch (details in the release notes): src/structs.h: OP_NONE
# of <sys/fcntl.h>; object_T padded to 24 bytes in n32 (SIGBUS). misc1.c:
# unsetenv. os_unix.c: sigaltstack takes the top of the stack; select()
# must not be restarted after SIGWINCH and SIGTSTP. channel.c: the pty
# master reports a hangup once only. pty.c: ptem and ldterm on the slave.
# message_test.c: the IRIX printf writes %p without "0x".
GIT_CEILING_DIRECTORIES=$D/build git apply -p1 $K/vim-$V-irix.patch

# --without-local-dir: configure adds -I/usr/local/include and
# -L/usr/local/lib when they exist; brimbelle never looks there.
# X11 (/usr/lib32, n32) gives the clipboard ("* and "+ registers), the
# xterm title and the X session (xsmp); no GUI. No gettext in brimbelle:
# messages in English. No pixman: no image support.
CC=c99 \
CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196" \
CPPFLAGS="-I$B/include/ncursesw -I$B/include" \
LDFLAGS="-n32 -L$B/lib32 -rpath $B/lib32" \
bash ./configure --prefix=$B --with-features=huge --enable-gui=no \
	--with-x --x-includes=/usr/include --x-libraries=/usr/lib32 \
	--with-tlib=ncursesw --disable-nls --disable-canberra \
	--disable-libsodium --disable-gpm --disable-sysmouse --disable-selinux \
	--disable-smack --without-wayland --with-compiledby=brimbelle \
	--without-local-dir > $W/configure.log 2>&1 || {
	tail -30 $W/configure.log >&2; exit 1; }
if egrep 'usr/local|nekoware' src/auto/config.mk > /dev/null; then
	echo "build.sh: config.mk names /usr/local or Nekoware" >&2; exit 1
fi
for f in HAVE_X11 HAVE_ICONV HAVE_TGETENT FEAT_TERMINAL; do
	egrep "^#define $f 1" src/auto/config.h > /dev/null || {
		echo "build.sh: $f not defined" >&2; exit 1; }
done
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
src/vim --version | sed -n 1,4p

if [ -n "$CHECK" ]; then
	# The test suite needs: an awk with fflush() (testdir/Makefile; the
	# IRIX awk has none: brim_gawk), seq and yes (IRIX has neither:
	# small scripts in $W/testbin), no X display (the X tests are
	# skipped), and a stdin that stays open: with /dev/null every Vim
	# that reads typed input (source!, getchar(), the terminal tests)
	# gets EOF and exits. A test that waits for more than 45 seconds is
	# killed with the rest of its file: some take longer on a 400 MHz
	# Octane, so runtest.vim (not installed) is given 150 seconds.
	(
	unset DISPLAY
	mkdir -p $W/testbin $W/tmp
	printf '%s\n' '#!/bin/sh' \
	    'case $# in 1) a=1 s=1 b=$1 ;; 2) a=$1 s=1 b=$2 ;; *) a=$1 s=$2 b=$3 ;; esac' \
	    'exec awk -v a=$a -v s=$s -v b=$b "BEGIN { for (i = a; s > 0 ? i <= b : i >= b; i += s) print i }"' \
	    > $W/testbin/seq
	printf '%s\n' '#!/bin/sh' 'while echo "${1:-y}"; do :; done' > $W/testbin/yes
	chmod 755 $W/testbin/seq $W/testbin/yes
	PATH=$W/testbin:$PATH
	TMPDIR=$W/tmp
	export PATH TMPDIR
	sed 's/RunningWithValgrind() ? 90000 : 45000/RunningWithValgrind() ? 90000 : 150000/' \
	    src/testdir/runtest.vim > src/testdir/runtest.vim.new
	mv src/testdir/runtest.vim.new src/testdir/runtest.vim
	mkfifo $W/tmp/stdin
	perl -e 'sleep 86400' > $W/tmp/stdin &
	P=$!
	gmake test > $W/test.log 2>&1 < $W/tmp/stdin || true
	kill $P
	)
	perl -ne 'print if /^Test results:/ .. /^(TEST FAILURE|ALL DONE)/' \
	    $W/test.log | egrep -v '^\s' | head -20
fi

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || {
	tail -30 $W/install.log >&2; exit 1; }
cd $S$B
# the freedesktop menu entries and icons serve no IRIX desktop
rm -rf share/applications share/icons
# evim (easy Vim) needs the GUI: not installed, nor is its man page
rm -f share/man/man1/evim.1
strip bin/vim bin/xxd
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
elfdump -Dl bin/vim | egrep 'lib'
ls -l bin
mkdir -p src/brim_vim
cp $D/dl/vim-$V.tar.gz $K/vim-$V-irix.patch src/brim_vim/
