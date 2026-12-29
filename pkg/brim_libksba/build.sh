#!/bin/sh
# build.sh: build libksba 1.9.2 (X.509 certificates, CMS and CRLs: the
# ASN.1 library of gpgsm and dirmngr) for brim_libksba with MIPSpro,
# against brim_libgpg_error (installed, or its stage through
# tools/overlay.sh), and install it in stage/brim_libksba; run its tests
# (gmake check: the certificates, CMS messages and CRLs of tests/samples).
# "build.sh again": go on in the tree of the last run.
set -e
V=1.9.2
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libksba
S=$D/stage/brim_libksba
B=/usr/brimbelle
W=$D/build/libksba
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
OVERLAY="brim_libgpg_error"
. $D/tools/overlay.sh
# pfx PACKAGE: the prefix of a package of the overlay (its stage) or
# installed (/usr/brimbelle), for the --with-*-prefix of configure
pfx() { case " $OVUSED " in *" $1 "*) echo $OV ;; *) echo $B ;; esac; }
# MIPSpro, as the other GnuPG packages (see brim_libgpg_error)
F="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196,1189"

if [ "$1" = again ] && [ -f $W/libksba-$V/config.status ]; then
	cd $W/libksba-$V
else
rm -rf $W
mkdir -p $W
cd $W
bunzip2 -c $D/dl/libksba-$V.tar.bz2 | tar xf -
cd libksba-$V
if [ -f $K/libksba-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/libksba-$V-irix.patch
	find . -name "*.orig" -print | xargs rm -f
fi
CC="c99 -n32" CFLAGS="$F" CPPFLAGS="-I$OV/include -I$B/include" \
LDFLAGS="-L$OV/lib32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --mandir=$B/share/man \
	--disable-static --disable-dependency-tracking --disable-silent-rules \
	--with-libgpg-error-prefix=`pfx brim_libgpg_error` \
	> $W/configure.out 2>&1 || { tail -30 $W/configure.out >&2; exit 1; }
egrep '^checking (for GPG Error|host system)' $W/configure.out || true
fi

# src/cert.c, cms-parser.c, cms.c, crl.c, ocsp.c at -O1: MIPSpro -O2 keeps
# a stale member of an automatic structure (brimbelle tools/mipspro,
# bug 7). Their parsers read a tag into ti, test it with
# if (ti.class == CLASS_UNIVERSAL && ...), read the next tag into ti
# inside that if, and test ti.class again: at -O2 the second test still
# sees CLASS_UNIVERSAL. _ksba_cms_parse_signed_data_part_2() then missed
# the certificates of a signed message with its content (the test
# t-cms-parser failed on samples/rsa-sample1.p7s: "Invalid CMS object").
# tools/mipspro/findstalemember.pl lists these five files, and no other
# file of the GnuPG stack.
: > $W/make.log
for _o in cert cms-parser cms crl ocsp; do
	gmake -C src $_o.lo CFLAGS="`echo $F | sed 's/-O2/-O1/'`" >> $W/make.log 2>&1 ||
		{ tail -20 $W/make.log >&2; exit 1; }
done
if gmake >> $W/make.log 2>&1; then :; else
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
	egrep '^(PASS|FAIL|ERROR|SKIP|XFAIL|XPASS|# )' $W/check.log | sort | uniq -c | sort -rn | sed 30q || true
	egrep '^(FAIL|ERROR)' $W/check.log | sed 20q || true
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

mkdir -p src/brim_libksba
cp $D/dl/libksba-$V.tar.bz2 src/brim_libksba/
if [ -f $K/libksba-$V-irix.patch ]; then cp $K/libksba-$V-irix.patch src/brim_libksba/; fi
cd $S
find . \( -type f -o -type l \) -print | sort
