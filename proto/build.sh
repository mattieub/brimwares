#!/bin/sh
# Build pfproto.o, a loadable module for the IP30 (Octane) 64-bit kernel.
# Flags: /var/sysgen/Makefile.kernloadio (loadable: -G 0, force_jalr) for
# IP30, plus the CCOPTS of /var/sysgen/system/irix.sm that change headers.
set -e
cd `dirname $0`
CC=/usr/bin/cc
CFLAGS="-D_KERNEL -DMP_STREAMS -D_MP_NETLOCKS -DMRSP_AS_MR \
 -fullwarn -non_shared -G 0 -TARG:force_jalr \
 -TENV:kernel -OPT:space -OPT:Olimit=0 -CG:unique_exit=on \
 -TENV:X=1 -OPT:IEEE_arithmetic=1 -OPT:roundoff=0 \
 -OPT:wrap_around_unsafe_opt=off \
 -64 -mips4 -D_PAGESZ=16384 -D_MIPS3_ADDRSPACE \
 -DIP30 -DR10000 -DMP -DCELL_PREPARE -DBHV_PREPARE -TARG:processor=r10000 \
 -DPTE_64BIT -DR10K_LLSC_WAR -DINET6 -DCELL_CAPABLE \
 -xansi -O2 -LANG:vla=off"
$CC $CFLAGS -c pfproto.c -o pfproto.o
# Nothing may remain unresolved but kernel symbols; list them for review.
echo "undefined symbols (resolved by ml against the running kernel):"
nm -u pfproto.o 2>/dev/null | awk '{print $NF}' | sort -u | tr '\n' ' '
echo
