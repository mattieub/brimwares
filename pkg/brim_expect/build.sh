#!/bin/sh
# build.sh: build expect 5.45.4 for brim_expect with MIPSpro against the
# installed brim_tcl, and install it in stage/brim_expect.
# CHECK=1 also runs the test suite (gmake test: build/expect/check.log).
set -e
V=5.45.4
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_expect
S=$D/stage/brim_expect
B=/usr/brimbelle
W=$D/build/expect
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
CONFIG_SHELL=$B/bin/bash
export PATH CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/expect$V.tar.gz | tar xf -
cd expect$V
# the declarations C99 requires (MIPSpro, -diag_error 1196)
patch -p1 -s < $K/expect-$V-c99.patch
find . -name '*.orig' -print | xargs rm -f

# configure runs without -diag_error 1196: its test programs call exit(),
# fork(), kill()... without their headers, and would find neither
# termios nor memcpy (and stop). The C code of expect gets it on the
# gmake command line. cc-3970 (pointer converted to an integer of the
# same size) is harmless in n32.
# -D_SGI_MP_SOURCE: errno is (*__oserror()), the errno of the thread, as
# in every brimbelle library: brim_tcl loads libpthread, and with it the
# global errno is not always the one that the C library sets
# (tools/errnocheck.sh; 5.45.4-2 and earlier used it).
CF="-n32 -mips4 -TARG:proc=r12000 -O2 -woff 3970 -D_SGI_MP_SOURCE"
CC=c99 CFLAGS="$CF" LDFLAGS=-n32 \
bash ./configure --prefix=$B --libdir=$B/lib32 --mandir=$B/share/man \
	--with-tcl=$B/lib32 > $W/configure.log 2>&1 ||
	{ tail -30 $W/configure.log; exit 1; }
egrep "^checking (for Tcl (configuration|private)|for SVR4 style pty|for _getpty|for struct termios|stty to use|if stty reads|sane default stty|if signals need)" \
	$W/configure.log || true
# configure takes /usr/local/bin/stty if there is one
grep 'STTY_BIN=\\"/bin/stty\\"' Makefile > /dev/null ||
	{ echo "build.sh: expect would not use /bin/stty" >&2; exit 1; }
C=`sed -n 's/^CFLAGS[	 ]*=[	 ]*//p' Makefile`
# no DESTDIR here: SCRIPTDIR is compiled with it
gmake CFLAGS="$C -diag_error 1035,1196" > $W/make.log 2>&1 ||
	{ tail -30 $W/make.log; exit 1; }

# a first check: the built expect drives a program through a pty
x=`LD_LIBRARYN32_PATH=. ./expect -c 'log_user 0
spawn sh -c {read x; echo got:$x}
send "IRIX\r"
expect -re {got:([A-Z]+)} {puts -nonewline "$expect_out(1,string) "}
expect eof
puts [lrange [wait] 2 3]' < /dev/null 2>&1`
case "$x" in
"IRIX 0 0") echo "check: $x" ;;
*) echo "build.sh: the built expect fails its first check: $x" >&2; exit 1 ;;
esac

if [ -n "$CHECK" ]; then
	touch $W/tmp.marker
	gmake test > $W/check.log 2>&1 < /dev/null || true
	egrep "^all.tcl:|^==== .* FAILED|^Files with failing tests" $W/check.log || true
	echo "files left in /tmp and /var/tmp:"
	find /tmp /var/tmp -user `id -un` -newer $W/tmp.marker -print 2> /dev/null || true
fi

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 ||
	{ tail -30 $W/install.log; exit 1; }
cd $S$B
# the example scripts that need Tk (not in brimbelle)
for f in multixterm tknewsbiff tkpasswd xkibitz xpstat; do
	rm -f bin/$f share/man/man1/$f.1
done
# autoexpect writes "#!/usr/local/bin/expect" when PATH has no expect
sed "s|^set expectpath /usr/local/bin|set expectpath $B/bin|" bin/autoexpect > $W/autoexpect
cat $W/autoexpect > bin/autoexpect
grep "^set expectpath $B/bin" bin/autoexpect > /dev/null
# the scripts start tclsh through sh: the one of brim_tcl, which finds
# Expect, not another tclsh that PATH would give first. fixline1 writes
# them with >, and the install-sh of expect, without -m, keeps that
# 0644 mode: they are made executable here.
for f in bin/*; do
	test $f = bin/expect && continue
	sed "s|^exec tclsh \"\$0\"|exec $B/bin/tclsh \"\$0\"|" $f > $W/script
	cat $W/script > $f
	grep "^exec $B/bin/tclsh " $f > /dev/null ||
		{ echo "build.sh: $f does not start $B/bin/tclsh" >&2; exit 1; }
	chmod 755 $f
done
# no global errno left (see -D_SGI_MP_SOURCE above)
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
mkdir -p src/brim_expect
cp $D/dl/expect$V.tar.gz $K/expect-$V-c99.patch src/brim_expect/
