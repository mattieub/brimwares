#!/bin/sh
# build.sh: build GNU readline 8.3 (with its official patches 001 to
# 006) for brim_readline with MIPSpro, brim_bash and brim_gmake, over the
# termcap functions of brim_ncurses, and install it in stage/brim_readline.
set -e
V=8.3
P="001 002 003 004 005 006"
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) write their temporary files in
# TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_readline
S=$D/stage/brim_readline
B=/usr/brimbelle
W=$D/build/readline
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/readline-$V.tar.gz | tar xf -
cd readline-$V
# the official patches of GNU are context diffs, which git apply does not
# read: the patch of IRIX applies them
for p in $P; do
	/usr/sbin/patch -p0 -s < $D/dl/readline83-$p
done
find . -name '*.orig' -exec rm -f {} \;
echo "patch level `tail -1 patchlevel`"
# posixselect.h: sigset_t (<signal.h>), which the sys/select.h of IRIX
# does not give; rltty.c: the tcgetattr of IRIX fails with ENOSYS on a
# pipe, taken as ENOTTY (as in the readline of bash); complete.c: no %zd
# in the printf of IRIX
GIT_CEILING_DIRECTORIES=$D/build git apply -p1 $K/readline-$V-irix.patch

# bash_cv_termcap_lib=libncursesw: the termcap functions of brim_ncurses
#   (configure would take libtermcap.so of IRIX, a link to its old
#   libcurses); --with-shared-termcap-library links libreadline.so with
#   it, so that the programs need not name it.
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (any program may load it with libpthread).
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -D_SGI_SOURCE: with c99, the headers of IRIX hide what is not strict C
#   or POSIX (sigset_t in <signal.h>, for example).
# The shared libraries are linked by the ld of IRIX (support/shobj-conf:
#   ld -shared -no_unresolved -soname): LDFLAGS in the spelling of ld.
CC="c99 -n32" \
CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196" \
CPPFLAGS=-D_SGI_SOURCE \
LDFLAGS="-L$B/lib32 -rpath $B/lib32" \
bash_cv_termcap_lib=libncursesw \
bash ./configure --prefix=$B --libdir=$B/lib32 --mandir=$B/share/man \
	--infodir=$B/share/info --enable-shared --enable-static \
	--enable-multibyte --with-curses --with-shared-termcap-library \
	--disable-install-examples \
	> $W/configure.log 2>&1 || { tail -30 $W/configure.log >&2; exit 1; }
egrep 'termcap|multibyte|shared' $W/configure.log || true
egrep '^(SHOBJ_LD|SHOBJ_LDFLAGS|SHLIB_XLDFLAGS|SHLIB_LIBS|TERMCAP_LIB) *=' shlib/Makefile
# SHLIB_LIBS with -lc: ld -shared does not add the libc, and -no_unresolved
# only warns (the IRIX readline of Nekoware had the same fix)
gmake SHLIB_LIBS="-lncursesw -lc" > $W/make.log 2>&1 || {
	tail -30 $W/make.log >&2; exit 1; }
if egrep 'Unresolved' $W/make.log > /dev/null; then
	echo "build.sh: unresolved symbols:" >&2
	egrep 'Unresolved' $W/make.log | head >&2; exit 1
fi
gmake -C examples rl rlversion histexamp > $W/examples.log 2>&1 || {
	tail -30 $W/examples.log >&2; exit 1; }
# GNU readline in a pty (brim_expect): the editing keys of emacs mode and
# file name completion, with examples/rl (static, the same code)
(cd examples && expect -f $K/rltest.exp) > $W/rltest.log 2>&1 || {
	cat $W/rltest.log >&2; echo "build.sh: rltest.exp failed" >&2; exit 1; }
egrep '^(ok|FAIL)' $W/rltest.log

rm -rf $S
gmake install DESTDIR=$S SHLIB_LIBS="-lncursesw -lc" > $W/install.log 2>&1 || {
	tail -30 $W/install.log >&2; exit 1; }
cd $S$B
rm -rf share/doc share/readline
chmod 755 lib32/libreadline.so.[0-9]* lib32/libhistory.so.[0-9]*
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in lib32/libreadline.so.[0-9]* lib32/libhistory.so.[0-9]*; do
	echo "== $f"; elfdump -L $f | egrep 'SONAME|RPATH|NEEDED'
done
ls lib32/pkgconfig && cat lib32/pkgconfig/readline.pc | egrep 'Libs|Requires'
# programs linked with the staged shared library, as the readline module
# of Python will be, run under _RLDN32_ROOT=$S:/ (rld reads their RPATH
# before LD_LIBRARYN32_PATH, which would leave them the installed one).
# rlv prints its version, reads a line from a pipe and adds it to the
# history: readline echoes the line (on a pipe, tcgetattr fails with
# ENOSYS, which the patch makes ENOTTY). rlx binds ^X to
# export-completions, which prints the count of matches (3: abc, abc1,
# abc2) with %lu (the printf of IRIX has no %zd).
cat > $W/rlv.c <<'EOC'
#include <stdio.h>
#include <stdlib.h>
#include <readline/readline.h>
#include <readline/history.h>
int main (void)
{
	char *l;

	printf ("readline %s (0x%04x)\n", rl_library_version, rl_readline_version);
	l = readline ("");
	if (l == NULL)
		return 1;
	add_history (l);
	printf ("read <%s>, history %d\n", l, history_length);
	free (l);
	return 0;
}
EOC
cat > $W/rlx.c <<'EOC'
#include <stdio.h>
#include <stdlib.h>
#include <readline/readline.h>
int main (void)
{
	char *l;

	rl_parse_and_bind ("\"\\C-x\": export-completions");
	l = readline ("> ");
	if (l == NULL)
		return 1;
	printf ("read <%s>\n", l);
	free (l);
	return 0;
}
EOC
for p in rlv rlx; do
	c99 -n32 -mips4 -O2 -diag_error 1196 -I$S$B/include -o $W/$p $W/$p.c \
		-L$S$B/lib32 -lreadline -rpath $B/lib32
done
elfdump -L $W/rlv | egrep 'NEEDED'
echo "from a pipe" | _RLDN32_ROOT=$S:/ $W/rlv > $W/rlv.out
cat $W/rlv.out
if egrep '^from a pipe$' $W/rlv.out > /dev/null; then :; else
	echo "build.sh: the line read from a pipe is not echoed" >&2; exit 1
fi
mkdir -p $W/xc
: > $W/xc/abc1
: > $W/xc/abc2
(cd $W/xc && printf 'ab\030\n' | _RLDN32_ROOT=$S:/ $W/rlx) > $W/rlx.out
cat $W/rlx.out
if egrep '^> ab3$' $W/rlx.out > /dev/null; then :; else
	echo "build.sh: export-completions printed a wrong count" >&2; exit 1
fi
mkdir -p src/brim_readline
cp $D/dl/readline-$V.tar.gz src/brim_readline/
for p in $P; do cp $D/dl/readline83-$p src/brim_readline/; done
cp $K/readline-$V-irix.patch src/brim_readline/
cp $K/rltest.exp src/brim_readline/
find . \( -type f -o -type l \) -print | sort
