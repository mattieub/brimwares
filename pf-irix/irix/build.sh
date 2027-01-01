#!/bin/sh
# build.sh: build the PF kernel module for IRIX 6.5 (IP30, 64-bit kernel).
#
#   sh irix/build.sh [file ...]   compile (all PF files by default)
#
# 1. The OpenBSD sources (upstream/openbsd-8.0, never modified) are copied
#    to build/src through irix/transform.pl (members IRIX structures lack).
# 2. Each file is compiled with MIPSpro, options of Makefile.kernloadio
#    for IP30; include order: irix/include (shadows and pf_compat.h),
#    build/src, upstream sys, then /usr/include.
# Every file is compiled even when one fails (all refusals in one pass);
# logs in build/log/FILE.log.  pf.c is compiled at -O1: MIPSpro bug 7
# (stale automatic member at -O2) hits pf_test() (findstalemember.pl).
cd `dirname $0`/.. || exit 1
TOP=`pwd`
UP=$TOP/upstream/openbsd-8.0/sys
SRC=$TOP/build/src
OBJ=$TOP/build/obj
LOG=$TOP/build/log
sh $TOP/irix/mkguards.sh || exit 1
mkdir -p $SRC/net $SRC/crypto $SRC/lib $OBJ $LOG

CC=c99
CFLAGS="-D_KERNEL -DPF_IRIX -DINET6 -DMP_STREAMS -D_MP_NETLOCKS -DMRSP_AS_MR \
 -fullwarn -non_shared -G 0 -TARG:force_jalr \
 -TENV:kernel -OPT:space -OPT:Olimit=0 -CG:unique_exit=on \
 -TENV:X=1 -OPT:IEEE_arithmetic=1 -OPT:roundoff=0 \
 -OPT:wrap_around_unsafe_opt=off \
 -64 -mips4 -D_PAGESZ=16384 -D_MIPS3_ADDRSPACE \
 -DIP30 -DR10000 -DMP -DCELL_PREPARE -DBHV_PREPARE -TARG:processor=r10000 \
 -DPTE_64BIT -DR10K_LLSC_WAR -DCELL_CAPABLE -LANG:vla=off \
 -woff 1174,1209"
INC="-I$TOP/irix/include -I$SRC -I$UP"

# sources: net/ files are transformed, the others copied
NET="pf pf_if pf_ioctl pf_lb pf_norm pf_osfp pf_ruleset pf_syncookies pf_table"
for f in $NET pfvar pfvar_priv; do
	case $f in pfvar|pfvar_priv) e=h ;; *) e=c ;; esac
	perl $TOP/irix/transform.pl < $UP/net/$f.$e > $SRC/net/$f.$e.new || exit 1
	cmp -s $SRC/net/$f.$e.new $SRC/net/$f.$e 2>/dev/null &&
	    rm $SRC/net/$f.$e.new || mv $SRC/net/$f.$e.new $SRC/net/$f.$e
done
# OpenBSD's radix tree, renamed next to IRIX's (transform.pl --radix)
for e in h c; do
	perl $TOP/irix/transform.pl --radix < $UP/net/radix.$e \
	    > $SRC/net/pf_radix.$e.new || exit 1
	cmp -s $SRC/net/pf_radix.$e.new $SRC/net/pf_radix.$e 2>/dev/null &&
	    rm $SRC/net/pf_radix.$e.new ||
	    mv $SRC/net/pf_radix.$e.new $SRC/net/pf_radix.$e
done

# M_PKTHDR is 0 on IRIX: a test of it in an mbuf's flags is always false
# (the pf_test() panic of 1/1/2027).  transform.pl removes the known one.
if /usr/bin/grep -n -e '& *M_PKTHDR' -e 'M_PKTHDR *&' $SRC/net/*.c $SRC/net/*.h; then
	echo "build.sh: M_PKTHDR tested in a flags word (always 0 on IRIX)"
	exit 1
fi
# struct pf_addr is 8-aligned on IRIX: no struct copy from SUNION2PF (an
# AF_INET one reads at offset 4; the pfr_walktree panic of 1/1/2027).
if /usr/bin/grep -n -e '= *\*SUNION2PF' $SRC/net/*.c $SRC/net/*.h; then
	echo "build.sh: struct pf_addr copied from SUNION2PF (unaligned on IRIX)"
	exit 1
fi

# in4_cksum.c, in6_cksum.c: transformed (transform.pl --cksum)
mkdir -p $SRC/netinet $SRC/netinet6
for f in netinet/in4_cksum netinet6/in6_cksum; do
	perl $TOP/irix/transform.pl --cksum < $UP/$f.c > $SRC/$f.c.new || exit 1
	cmp -s $SRC/$f.c.new $SRC/$f.c 2>/dev/null &&
	    rm $SRC/$f.c.new || mv $SRC/$f.c.new $SRC/$f.c
done

# other OpenBSD sources, compiled as they are from upstream/
UPS="crypto/md5 crypto/sha2 crypto/siphash lib/libkern/strlcpy
 lib/libkern/strlcat lib/libkern/strnlen netinet/in4_cksum
 netinet6/in6_cksum netinet/inet_nat64 kern/subr_tree"
# the IRIX layer (irix/src), compiled like PF
LAYER="pf_irix_kern pf_irix_mbuf pf_irix_if pf_irix_net pf_irix"
FILES=${*:-"$NET pf_radix $UPS $LAYER"}
ok=0; bad=0
for f in $FILES; do
	opt=-O2
	[ $f = pf ] && opt=-O1
	src=$SRC/net/$f.c
	case $f in
	pf_irix*) src=$TOP/irix/src/$f.c ;;
	netinet*_cksum) src=$SRC/$f.c ;;
	*/*) src=$UP/$f.c ;;
	esac
	f=`basename $f`
	if nice -19 $CC $CFLAGS $opt $INC -c $src -o $OBJ/$f.o \
	    > $LOG/$f.log 2>&1; then
		ok=`expr $ok + 1`
		w=`/usr/bin/grep -c WARNING $LOG/$f.log`
		echo "$f: ok ($w warnings)"
	else
		bad=`expr $bad + 1`
		e=`/usr/bin/grep -c ERROR $LOG/$f.log`
		echo "$f: FAILED ($e errors), first:"
		awk '/ERROR/ { p = $6; sub(".*/", "", p); sub(",", "", p); h = p ":" $NF; getline; print "   " h $0 }' \
		    $LOG/$f.log | sort -u | head -${PF_NERR:-8}
	fi
done
echo "== $ok compiled, $bad failed"
[ $bad = 0 ]
