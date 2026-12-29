#!/bin/sh
# check.sh: build and run the MIPSpro miscompilation tests with c99.
# Each test prints its results with the expected values.
cd `dirname $0` || exit 1
T=${TMPDIR:-$HOME}/mipspro-check.$$
mkdir -p $T || exit 1
for t in designated-init designated-init-enum notbool split-struct-arg \
    nul-string-init restrict-struct-copy stale-member; do
	echo "== $t"
	c99 -n32 -mips4 -O2 -o $T/$t $t.c && $T/$t
done
rm -rf $T
