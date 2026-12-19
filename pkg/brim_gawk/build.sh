#!/bin/sh
# build.sh: build gawk 5.4.2 for brim_gawk with MIPSpro c99 and
# brim_gmake, and install it in stage/brim_gawk.
# CHECK=1 also runs the test suite (results in build/gawk/check.log).
set -e
V=5.4.2
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) and the tests write their temporary
# files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_gawk
S=$D/stage/brim_gawk
B=/usr/brimbelle
W=$D/build/gawk
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/gawk-$V.tar.xz | tar xf -
cd gawk-$V
# awk.h: the C99 snprintf of IRIX libc (_xpg5_*), NEGATE_NUM (sign of
# a NaN on MIPS IV, used by interpret.h and node.c), prototypes of setenv
# and unsetenv; missing_d/setenv.c (replace.c): setenv and unsetenv on
# putenv; io.c: the slave pty is opened in the child, after setsid(), as
# on AIX and HP-UX; support/dfa.c, support/minrx.c: RE_DUP_MAX 0x7fff, not
# the 255 of the IRIX <limits.h>; builtin.c, support/charset.c: no %zu
# (IRIX printf)
GIT_CEILING_DIRECTORIES=$D/build git apply -p1 $K/gawk-$V-irix.patch

# no gettext, readline nor MPFR in brimbelle; the extensions (filefuncs,
# readdir, time...) in lib32/gawk
CC=c99 \
CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196" \
CPPFLAGS="-I$B/include" \
LDFLAGS="-n32 -L$B/lib32 -rpath $B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --disable-nls \
	--without-readline --without-mpfr > $W/configure.log 2>&1 || {
	tail -30 $W/configure.log >&2; exit 1; }
if egrep '^#define HAVE_SETENV' config.h > /dev/null; then
	echo "build.sh: setenv found: the replacement is not needed" >&2; exit 1
fi
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }

if [ -n "$CHECK" ]; then
	gmake check > $W/check.log 2>&1 < /dev/null || true
	egrep 'TESTS? FAILED|ALL TESTS PASSED|\] Error 1 \(ignored\)' \
		$W/check.log || true
fi

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || {
	tail -30 $W/install.log >&2; exit 1; }
cd $S$B
# bin/gawk-5.4.2 is a hard link to bin/gawk: inst would ship two copies
if [ -f bin/gawk-$V ] && [ ! -h bin/gawk-$V ]; then
	rm bin/gawk-$V
	ln -s gawk bin/gawk-$V
fi
strip bin/gawk libexec/awk/grcat libexec/awk/pwcat
# the IRIX strip leaves a DSO (ET_DYN) alone without -f
for f in lib32/gawk/*.so; do strip -f $f; done
rm -f lib32/gawk/*.la share/info/dir
# etc/profile.d/gawk.sh and gawk.csh only define shell functions to
# change AWKPATH and AWKLIBPATH, which gawk does not need
rm -f etc/profile.d/gawk.sh etc/profile.d/gawk.csh
rmdir etc/profile.d etc
# no persistent memory (PMA: configure leaves it out on IRIX): pm-gawk
rm -f share/man/man1/pm-gawk.1 share/info/pm-gawk.info
# gawk.1 gives the upstream defaults of AWKPATH and AWKLIBPATH; gawk
# writes the libexec path in passwd.awk and group.awk, not in ns_passwd.awk
sed -e "s|\.:/usr/local/share/awk|.:$B/share/awk|" \
	-e "s|\"/usr/local/lib/gawk\"|\"$B/lib32/gawk\"|" \
	share/man/man1/gawk.1 > share/man/man1/gawk.1.new
mv share/man/man1/gawk.1.new share/man/man1/gawk.1
sed "s|\"/usr/local/libexec/awk/\"|\"$B/libexec/awk/\"|" \
	share/awk/ns_passwd.awk > share/awk/ns_passwd.awk.new
mv share/awk/ns_passwd.awk.new share/awk/ns_passwd.awk
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
elfdump -Dl bin/gawk | egrep 'lib'
find . \( -type f -o -type l \) -print | egrep -v '^./share/(awk|info|man)/' | sort
# quick test of the staged gawk: printf of big numbers (C99 snprintf),
# -nan, ENVIRON (setenv, unsetenv), an extension, a{300} (RE_DUP_MAX)
bin/gawk 'BEGIN { printf "%d %d %s %s\n", 2^53, -2^31, -"+nan", ENVIRON["HOME"] != "" }'
AWKLIBPATH=lib32/gawk bin/gawk -l time 'BEGIN { print (gettimeofday() > 1e9) }'
bin/gawk 'BEGIN { ENVIRON["BRIMT"] = "set"; delete ENVIRON["HOME"]; system("echo $BRIMT ${HOME-unset}"); s = sprintf("%300s", ""); gsub(/ /, "a", s); print (s ~ /^a{300}$/) }'
mkdir -p src/brim_gawk
cp $D/dl/gawk-$V.tar.xz $K/gawk-$V-irix.patch src/brim_gawk/
