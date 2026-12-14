#!/bin/sh
# build.sh: build less 710 for brim_less with MIPSpro, brim_bash and
# brim_gmake, against brim_ncurses and brim_pcre2, and install it in
# stage/brim_less.
# CHECK=1 also runs the test suite (lesstest: build/less/check.log); its
# runtest needs a recent perl in PATH (brim_perl), not the IRIX perl 5.004.
set -e
V=710
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_less
S=$D/stage/brim_less
B=/usr/brimbelle
W=$D/build/less
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
CONFIG_SHELL=$B/bin/bash
export PATH CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/less-$V.tar.gz | tar xf -
cd less-$V
# lesstest/parse.c (tests only): IRIX has no strndup()
patch -p1 -s < $K/less-$V-irix.patch
find . -name '*.orig' -print | xargs rm -f

# configure takes the first terminal library that links: tinfow, tinfo,
# xcurses (none on IRIX), then ncursesw, the one of brim_ncurses.
# Regular expressions: PCRE2 (brim_pcre2), as git grep -P.
CC=c99 \
CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -diag_error 1035,1196 -woff 3970" \
CPPFLAGS="-I$B/include/ncursesw -I$B/include" \
LDFLAGS="-n32 -L$B/lib32 -rpath $B/lib32" \
bash ./configure --prefix=$B --mandir=$B/share/man \
	--with-regex=pcre2 --with-editor=vi > $W/configure.log 2>&1 || \
	{ tail -30 $W/configure.log; exit 1; }
egrep "^checking for (tgetent|pcre2|regcomp)|terminal library" $W/configure.log || true
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log; exit 1; }

# a first check: less as a filter (not a terminal), a search through
# PCRE2 with -p, and the version
x=`printf "one\ntwo IRIX\nthree\n" | ./less -p "IR(?=IX)" 2>&1 | tr "\n" " "`
case "$x" in
"one two IRIX three ") echo "check: $x" ;;
*) echo "build.sh: the built less fails its first check: $x" >&2; exit 1 ;;
esac
./less -V | head -1

if [ -n "$CHECK" ]; then
	touch $W/tmp.marker
	# gmake check passes the CFLAGS of less down to lesstest, without the
	# ncursesw headers: build less_t (less with -DLESSTEST), then lesstest
	# in its directory, and run runtest as gmake check does
	gmake LESSTEST=1 > $W/check-make.log 2>&1
	(cd lesstest && gmake SHELL=$B/bin/bash CC=c99 \
	    CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -I$B/include/ncursesw -I$B/include" \
	    LDFLAGS="-n32 -L$B/lib32 -rpath $B/lib32") >> $W/check-make.log 2>&1
	(cd lesstest && ./runtest -e -l ../less_t lt) > $W/check.log 2>&1 < /dev/null || true
	tail -20 $W/check.log
	echo "files left in /tmp and /var/tmp:"
	find /tmp /var/tmp -user `id -un` -newer $W/tmp.marker -print 2> /dev/null || true
fi

# less-osc8-open (OSC 8 links) is a POSIX shell script: ${1#...}, $( );
# the IRIX /bin/sh is a Bourne shell
sed '1s|^#!/bin/sh$|#!/usr/brimbelle/bin/bash|' less-osc8-open.sh > less-osc8-open.sh.new
mv less-osc8-open.sh.new less-osc8-open.sh
# less runs it through the shell; install.sh -c, without -m, keeps the
# mode of the file (the archive has it r-xr-xr-x, sed made it 0644)
chmod 755 less-osc8-open.sh
head -1 less-osc8-open.sh

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -30 $W/install.log; exit 1; }
test -x $S$B/libexec/less-osc8-open ||
	{ echo "build.sh: less-osc8-open is not executable" >&2; exit 1; }
mkdir -p $S$B/src/brim_less
cp $D/dl/less-$V.tar.gz $K/less-$V-irix.patch $S$B/src/brim_less/
