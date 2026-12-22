#!/bin/sh
# check.sh SAMU: builds with SAMU in a scratch directory of TMPDIR (samurai
# has no test suite): commands run by fork() and execve(), their output
# and exit status, a depfile kept in .ninja_deps (deps = gcc), rebuilds on
# changed times, restat, rspfile, -n, -t clean, and NINJA_STATUS (the
# counters printed by snprintf). Prints "check.sh: N checks passed".
X=$1
T=${TMPDIR:-/var/tmp}/samucheck.$$
rm -rf $T
mkdir $T
cd $T || exit 1
n=0
ok() { n=`expr $n + 1`; }
fail() { echo "check.sh: FAILED: $*" >&2; cd /; rm -rf $T; exit 1; }
cat > build.ninja <<'END'
rule cat
  command = cat $in > $out
rule dep
  command = echo "$out: hdr.h" > $out.d && cat $in hdr.h > $out
  depfile = $out.d
  deps = gcc
rule rsp
  command = cat $out.rsp > $out
  rspfile = $out.rsp
  rspfile_content = $in
rule keep
  command = echo ran >> keep.log; test -f $out || cat $in > $out
  restat = 1
rule fail
  command = echo to stderr >&2; exit 3
build a: cat src
build b: dep a
build r: rsp a b
build k: keep src
build c: cat k
build f: fail
default b r c
END
echo src > src
echo hdr > hdr.h
sleep 1

NINJA_STATUS='[%s/%t %f %r %u %p] ' $X -j 1 > out1 2>&1 || fail "first build: `cat out1`"
[ "`cat b`" = "src
hdr" ] && ok || fail "b is `cat b`"
[ "`cat r`" = "a b" ] && ok || fail "rsp file: r is `cat r`"
[ -f b.d ] && fail "the depfile b.d was not removed" || ok
grep '^\[5/5 4 1 0  80%\] ' out1 > /dev/null && ok || fail "status: `cat out1`"

$X > out2 2>&1 || fail "second build"
grep "nothing to do" out2 > /dev/null && ok || fail "not up to date: `cat out2`"

sleep 1
echo hdr2 > hdr.h
$X > out3 2>&1 || fail "build after hdr.h"
[ "`cat b`" = "src
hdr2" ] && ok || fail "b not rebuilt from the deps log: `cat b`"
grep "cat a hdr.h" out3 > /dev/null && ok || fail "`cat out3`"
grep "cat src" out3 > /dev/null && fail "a rebuilt: `cat out3`" || ok

sleep 1
echo src2 > src
cp c c.before
$X c > out4 2>&1 || fail "build after src"
[ "`wc -l < keep.log`" -eq 2 ] && ok || fail "keep did not run again"
grep "cat k" out4 > /dev/null && fail "restat: c rebuilt" || ok

$X f > out5 2>&1 && fail "a failing job succeeded"
grep "job failed with status 3" out5 > /dev/null && ok || fail "`cat out5`"
grep "to stderr" out5 > /dev/null && ok || fail "stderr lost: `cat out5`"

$X -n b r > out6 2>&1 || fail "-n"
[ -f b ] && ok || fail "-n removed b"

$X -t clean > out7 2>&1 || fail "-t clean: `cat out7`"
[ -f a ] || [ -f b ] || [ -f r ] && fail "-t clean left outputs" || ok

$X -j 4 > out8 2>&1 || fail "-j 4: `cat out8`"
[ -f b ] && [ -f r ] && [ -f c ] && ok || fail "-j 4: `cat out8`"

cd /
rm -rf $T
echo "check.sh: $n checks passed"
