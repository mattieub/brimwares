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

FILES=${*:-"$NET"}
ok=0; bad=0
for f in $FILES; do
	opt=-O2
	[ $f = pf ] && opt=-O1
	if nice -19 $CC $CFLAGS $opt $INC -c $SRC/net/$f.c -o $OBJ/$f.o \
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
