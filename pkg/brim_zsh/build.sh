#!/bin/sh
# build.sh: build zsh 5.9.2 for brim_zsh with MIPSpro, brim_bash and
# brim_gmake, against brim_ncurses, brim_pcre2 and brim_libiconv, and
# install it in stage/brim_zsh.
# CHECK=1 also runs the test suite (results in build/zsh/check.log).
# BRIM_STAGEDEPS: products not installed yet (for instance
# "brim_xz brim_pcre2 brim_libiconv") whose stage is used first.
set -e
V=5.9.2
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_zsh
S=$D/stage/brim_zsh
B=/usr/brimbelle
W=$D/build/zsh
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
CPPFLAGS=
LDFLAGS=
for p in $BRIM_STAGEDEPS; do
	PATH=$D/stage/$p$B/bin:$PATH
	CPPFLAGS="$CPPFLAGS -I$D/stage/$p$B/include"
	LDFLAGS="$LDFLAGS -L$D/stage/$p$B/lib32"
	LD_LIBRARYN32_PATH=$D/stage/$p$B/lib32${LD_LIBRARYN32_PATH:+:$LD_LIBRARYN32_PATH}
	export LD_LIBRARYN32_PATH
done
export PATH

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/zsh-$V.tar.xz | tar xf -
cd zsh-$V
# Mattieu's patch: Src/jobs.c (the SGI prctl() has no PR_SET_NAME),
# Src/Modules/datetime.c (errno left at ENOENT by the IRIX localtime())
patch -p0 -s < $K/zsh-$V-irix.patch
find . -name '*.orig' -print | xargs rm -f

# cc-3970 (pointer converted to an integer of the same size) is harmless
# in n32. The ncursesw headers are in include/ncursesw (brim_ncurses).
CC=c99 \
CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -diag_error 1035,1196 -woff 3970" \
CPPFLAGS="$CPPFLAGS -I$B/include/ncursesw -I$B/include" \
LDFLAGS="-n32$LDFLAGS -L$B/lib32 -rpath $B/lib32" \
bash ./configure --prefix=$B --enable-etcdir=$B/etc \
	--with-term-lib="ncursesw" --disable-dynamic --disable-gdbm \
	--enable-pcre --disable-cap
# --disable-dynamic leaves the modules that are not built in at link=no:
# build them all in (Mattieu's notes), but the Linux ones (attr, cap),
# gdbm and the example module
cp config.modules config.modules.orig
sed -e '/gdbm/b' -e '/zsh\/cap /b' -e '/zsh\/attr /b' -e '/zsh\/example /b' \
	-e 's/link=no/link=static/' config.modules.orig > config.modules
# zsh puts /usr/local/share/zsh/site-functions first in fpath when its
# prefix is not /usr/local (fixed_sitefndir): brimbelle does not look in
# /usr/local. Its own site-functions directory stays in fpath.
NOFIX=fixed_sitefndir=
gmake "$NOFIX" prep
gmake "$NOFIX"

if [ -n "$CHECK" ]; then
	# the test harness and zsh itself write their temporary files at
	# $TMPPREFIX, /tmp/zsh by default: keep them in the build directory
	mkdir -p $W/tmp
	TMPPREFIX=$W/tmp/zsh
	export TMPPREFIX
	# X04zlehighlight hangs forever in zpty on IRIX (Mattieu's notes)
	rm -f Test/X04zlehighlight.ztst
	# no pipe: the tests would get SIGTTOU
	gmake "$NOFIX" check > $W/check.log 2>&1 < /dev/null || true
	egrep '^Test .* failed|^[0-9]+ successful|^[0-9]+ failed|^[0-9]+ skipped|was skipped' \
		$W/check.log || true
fi

rm -rf $S
gmake "$NOFIX" install DESTDIR=$S
cd $S$B
# bin/zsh-5.9.2 is a hard link to bin/zsh: inst would ship two copies
rm -f bin/zsh-$V
ln -s zsh bin/zsh-$V
strip bin/zsh
mkdir -p src/brim_zsh
cp $D/dl/zsh-$V.tar.xz $K/zsh-$V-irix.patch src/brim_zsh/
