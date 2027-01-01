#!/bin/sh
# IRIX port of PF: check that pfctl and the module give every structure
# they share through ioctl the same size and member offsets.
#   sh irix/pfctl/layout.sh		(from ~/pf-irix, after both builds)
TOP=`pwd`
UP=$TOP/upstream/openbsd-8.0
SRC=$TOP/build/src
OUT=$TOP/build/pfctl/layout
mkdir -p $OUT
perl $TOP/irix/pfctl/layout.pl < $SRC/net/pfvar.h > $OUT/layout.c || exit 1
# kernel: the options of irix/build.sh
KFLAGS=`awk '/^CFLAGS="/ { p = 1 } p { sub(/\\$/, ""); printf "%s ", $0 } p && /"$/ { exit }' $TOP/irix/build.sh | sed 's/^CFLAGS="//; s/" *$//'`
c99 $KFLAGS -O0 -I$TOP/irix/include -I$SRC -I$UP/sys -c $OUT/layout.c \
    -o $OUT/kern.o > $OUT/kern.log 2>&1 || { cat $OUT/kern.log; exit 1; }
# pfctl: the options of irix/pfctl/build.sh
c99 -64 -mips4 -O0 -DPF_IRIX -D_SGI_SOURCE -D_BSD_TYPES -woff 1174,1209 \
    -I$TOP/irix/pfctl/include -I$SRC -I$UP/sys -I$UP/include -c $OUT/layout.c \
    -o $OUT/user.o > $OUT/user.log 2>&1 || { cat $OUT/user.log; exit 1; }
for w in kern user; do
	nm $OUT/$w.o | awk -F'|' '$NF ~ /pfl_/ { gsub(/ /, "", $3); gsub(/ /, "", $NF); print $NF, $3 }' |
	    sort > $OUT/$w.txt
done
n=`wc -l < $OUT/kern.txt`
if cmp -s $OUT/kern.txt $OUT/user.txt; then
	echo "layout: $n checks, kernel and pfctl agree"
else
	echo "layout: MISMATCH (name kernel-size user-size; M_: offset+1)"
	join $OUT/kern.txt $OUT/user.txt | awk '$2 != $3'
	join -v1 $OUT/kern.txt $OUT/user.txt | sed 's/^/only kernel: /'
	join -v2 $OUT/kern.txt $OUT/user.txt | sed 's/^/only pfctl: /'
	exit 1
fi
