#!/bin/sh
# build.sh: build GNU bash 5.3 with the official patches 001-020 (5.3.20)
# for brim_bash with MIPSpro, the IRIX tools and brim_gmake, and install
# it in stage/brim_bash. CHECK=1 also runs the test suite (gmake check).
set -e
V=5.3
PL=20
D=${BRIM:-$HOME/brimbelle}
K=$D/pkg/brim_bash
S=$D/stage/brim_bash
B=/usr/brimbelle
W=$D/build/bash
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

rm -rf $W
mkdir -p $W/tmp
# the compilers (MIPSpro: /tmp, gcc: /var/tmp) and the tests write their
# temporary files in TMPDIR
TMPDIR=$W/tmp
export TMPDIR
cd $W
gzip -dc $D/dl/bash-$V.tar.gz | tar xf -
cd bash-$V
i=1
while [ $i -le $PL ]; do
	patch -p0 -s < $D/dl/bash-$V-patches/bash53-`printf %03d $i`
	i=`expr $i + 1`
done
grep "define PATCHLEVEL $PL" patchlevel.h > /dev/null
# readline: parens.c needs signal.h for sigset_t; rltty.c: the IRIX
# tcgetattr() fails with ENOSYS on a pipe; config-top.h: default PATH
patch -p1 -s < $K/bash-$V-irix.patch
find . -name '*.orig' -print | xargs rm -f

# bash_cv_getenv_redef=no: the IRIX putenv() takes a const char *, which
#   the getenv/putenv replacement of lib/sh/getenv.c does not match; bash
#   keeps its own environment list anyway.
# --without-bash-malloc: the IRIX malloc.
bash_cv_getenv_redef=no \
CC=c99 CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -diag_error 1035,1196" LDFLAGS=-n32 \
/bin/sh ./configure --prefix=$B --libdir=$B/lib32 --disable-nls \
	--without-bash-malloc
# MIPSpro 7.4.4m -O2 miscompiles subst.c: $( ) and $(( )) lose the first
# character of their text ("echo" runs "cho"). -O1 (and -O0) are right.
gmake subst.o CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O1 -diag_error 1035,1196"
gmake

# the test driver (gmake check) runs run-all with /bin/sh, which cannot
# parse it on IRIX: run it with the new bash
if [ -n "$CHECK" ]; then
	mkdir -p $W/tmp
	gmake recho zecho printenv xcase
	# four tests write in /tmp whatever TMPDIR says (exec17.sub leaves
	# /tmp/output-PID behind): point them to $W/tmp (builtins.right
	# prints the directory of builtins1.sub)
	/usr/bin/perl -pi -e "s|/tmp/|$W/tmp/|g" tests/exec6.sub \
		tests/exec17.sub tests/glob10.sub
	/usr/bin/perl -pi -e "s|/tmp/bash-dir-a|$W/tmp/bash-dir-a|g; \
		s|CDPATH=\.:/tmp\$|CDPATH=.:$W/tmp|" tests/builtins1.sub \
		tests/builtins.right
	touch $W/tmp/marker
	(cd tests && PATH=$W/bash-$V:$PATH TMPDIR=$W/tmp THIS_SH=$W/bash-$V/bash \
		BUILD_DIR=$W/bash-$V $W/bash-$V/bash run-all) > $W/check.log 2>&1 || true
	echo "files left in /tmp and /var/tmp:"
	find /tmp /var/tmp -user `id -un` -newer $W/tmp/marker -print 2> /dev/null || true
fi

rm -rf $S
gmake install DESTDIR=$S
cd $S$B
# info pages need GNU info; the HTML and text documents are in the source
rm -rf share/info share/doc
/usr/bin/strip bin/bash
mkdir -p src/brim_bash
cp $D/dl/bash-$V.tar.gz $K/bash-$V-irix.patch src/brim_bash/
cd $D/dl && tar cf $S$B/src/brim_bash/bash-$V-patches.tar bash-$V-patches
