#!/bin/sh
# build.sh: build libgcrypt 1.12.5 (the cryptographic library of GnuPG:
# ciphers, hashes, MACs, public keys, the random generator) for
# brim_libgcrypt with MIPSpro, against brim_libgpg_error
# (installed, or its stage through tools/overlay.sh), and install it in
# stage/brim_libgcrypt; run its tests (gmake check) and a test of the
# staged library by published known answers (gcrypttest.c).
# "build.sh again": go on in the tree of the last run.
set -e
V=1.12.5
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libgcrypt
S=$D/stage/brim_libgcrypt
B=/usr/brimbelle
W=$D/build/libgcrypt
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
OVERLAY="brim_libgpg_error"
. $D/tools/overlay.sh
# pfx PACKAGE: the prefix of a package of the overlay (its stage) or
# installed (/usr/brimbelle), for the --with-*-prefix of configure
pfx() { case " $OVUSED " in *" $1 "*) echo $OV ;; *) echo $B ;; esac; }
# MIPSpro, as the other GnuPG packages (see brim_libgpg_error); its test
# suite (known answers of each algorithm) checks the code MIPSpro makes.
# -INLINE:must=...: the inliner of MIPSpro stops inlining into a function
# once it passes a size ("exceeds hard function size limit", shown by
# -INLINE:list=ON), and the transforms of the hashes, unrolled, pass it
# after a few rounds: the static inline rotations and loads of bithelp.h
# and bufhelp.h (and Sum0/Sum1 of sha512.c) became calls, 619 in the
# transform of SHA-256. These names are inlined everywhere instead:
# SHA-256 went from 88 to 31 cycles a byte (bench-slope), SHA-1 and
# SHA-512 gained 13 and 8 %, and the rest (AES, ChaCha20, SHA-3) did not
# move.
INL="-INLINE:must=rol,ror,rotr64,buf_get_be32,buf_get_le32,buf_get_le64,buf_put_le32,Sum0,Sum1"
F="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON $INL -D_SGI_MP_SOURCE -diag_error 1035,1196,1189"

if [ "$1" = again ] && [ -f $W/libgcrypt-$V/config.status ]; then
	cd $W/libgcrypt-$V
else
rm -rf $W
mkdir -p $W
cd $W
bunzip2 -c $D/dl/libgcrypt-$V.tar.bz2 | tar xf -
cd libgcrypt-$V
if [ -f $K/libgcrypt-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/libgcrypt-$V-irix.patch
	find . -name "*.orig" -print | xargs rm -f
fi
# --enable-random=linux: the random devices /dev/random and /dev/urandom
#   (rndoldlinux.c: Linux in name only), which IRIX 6.5 has; no
#   getentropy() on IRIX. The jitter entropy collector stays (an extra
#   source for the DRBG).
# --disable-asm: the MPI assembler of config.links for IRIX is mpi/mips3,
#   written for 64-bit limbs, and a limb is an unsigned long, 32 bits in
#   n32: the generic C code. The MIPS assembler of longlong.h is for gcc
#   only: with MIPSpro, umul_ppmm is a product of two unsigned long long
#   (64 bits, a dmultu of MIPS IV).
CC="c99 -n32" CFLAGS="$F" CPPFLAGS="-I$OV/include -I$B/include" \
LDFLAGS="-L$OV/lib32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --mandir=$B/share/man \
	--disable-static --disable-dependency-tracking --disable-silent-rules \
	--with-libgpg-error-prefix=`pfx brim_libgpg_error` --enable-random=linux --disable-asm \
	--disable-doc \
	> $W/configure.out 2>&1 || { tail -30 $W/configure.out >&2; exit 1; }
sed -n '/Libgcrypt v/,$p' $W/configure.out | sed 30q
fi

if gmake > $W/make.log 2>&1; then :; else
	egrep 'error:|c99: ERROR|Error [0-9]|\*\*\*' $W/make.log | sort | uniq -c | sed 30q >&2
	tail -25 $W/make.log >&2
	exit 1
fi
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`"
egrep 'cc-[0-9]+ c99: WARNING' $W/make.log | sed 's/.*\(cc-[0-9]*\) c99: WARNING File = \([^,]*\),.*/\1 \2/' | sort | uniq -c | sort -rn | sed 40q || true

if [ -z "$NOCHECK" ]; then
	# the test programs need the libraries of the overlay (not installed)
	(
	_RLDN32_ROOT=$OVROOT:/
	export _RLDN32_ROOT
	if gmake check > $W/check.log 2>&1; then echo "gmake check: PASS"; else echo "gmake check: FAIL"; fi
	)
	# the counts, then every result that is not a PASS
	egrep '^(PASS|FAIL|ERROR|SKIP|XFAIL|XPASS):' $W/check.log | sed 's/:.*//' | sort | uniq -c || true
	egrep '^(FAIL|ERROR|SKIP|XFAIL|XPASS):' $W/check.log || true
fi

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -30 $W/install.log >&2; exit 1; }
# the *-config scripts and the .pc files keep the flags of the libraries
# that configure found: those of the overlay for a package that is not
# installed yet
for f in `ls $S$B/bin/*-config $S$B/lib32/pkgconfig/*.pc 2>/dev/null || true`; do
	if grep "$OV" $f > /dev/null; then
		sed "s|$OV|$B|g" $f > $W/cfg.tmp
		cat $W/cfg.tmp > $f
		rm -f $W/cfg.tmp
		echo "build.sh: overlay paths replaced in $f"
	fi
done
. $D/tools/stagecheck.sh

mkdir -p $W/t
cd $W/t
c99 -n32 -mips4 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196,1189 -I$S$B/include -I$OV/include -o gcrypttest $K/gcrypttest.c \
	-L$S$B/lib32 -L$OV/lib32 -lgcrypt -lgpg-error -Wl,-rpath,$B/lib32 > cc.out 2>&1 || { cat cc.out >&2; exit 1; }
(
_RLDN32_ROOT=$S:$OVROOT:/
export _RLDN32_ROOT
# LIBGCRYPT_FORCE_FIPS_MODE: the system asks for FIPS mode, which must
# stay off (locked out without thread-local storage, see the patch)
LIBGCRYPT_FORCE_FIPS_MODE=1 ./gcrypttest
$S$B/bin/dumpsexp --version | sed 1q
) > gcrypttest.out 2>&1 || { cat gcrypttest.out >&2; exit 1; }
cat gcrypttest.out
egrep '^all passed$' gcrypttest.out > /dev/null ||
	{ echo "build.sh: the test of the staged library failed" >&2; exit 1; }

cd $S$B
mkdir -p src/brim_libgcrypt
cp $D/dl/libgcrypt-$V.tar.bz2 $K/gcrypttest.c src/brim_libgcrypt/
if [ -f $K/libgcrypt-$V-irix.patch ]; then cp $K/libgcrypt-$V-irix.patch src/brim_libgcrypt/; fi
cd $S
find . \( -type f -o -type l \) -print | sort
