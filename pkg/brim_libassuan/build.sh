#!/bin/sh
# build.sh: build libassuan 3.0.2 (the IPC library of GnuPG: the Assuan
# protocol between gpg, gpg-agent, dirmngr and pinentry) for
# brim_libassuan with MIPSpro, against brim_libgpg_error
# (installed, or its stage through tools/overlay.sh), and install it in
# stage/brim_libassuan; run its tests (gmake check).
# Built WITHOUT descriptor passing: see below.
# "build.sh again": go on in the tree of the last run.
set -e
V=3.0.2
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libassuan
S=$D/stage/brim_libassuan
B=/usr/brimbelle
W=$D/build/libassuan
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
OVERLAY="brim_libgpg_error"
. $D/tools/overlay.sh
# pfx PACKAGE: the prefix of a package of the overlay (its stage) or
# installed (/usr/brimbelle), for the --with-*-prefix of configure
pfx() { case " $OVUSED " in *" $1 "*) echo $OV ;; *) echo $B ;; esac; }
F="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196,1189"

if [ "$1" = again ] && [ -f $W/libassuan-$V/config.status ]; then
	cd $W/libassuan-$V
else
rm -rf $W
mkdir -p $W
cd $W
bunzip2 -c $D/dl/libassuan-$V.tar.bz2 | tar xf -
cd libassuan-$V
if [ -f $K/libassuan-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/libassuan-$V-irix.patch
	find . -name "*.orig" -print | xargs rm -f
fi
# NO DESCRIPTOR PASSING (ac_cv_member_struct_cmsghdr_cmsg_len=no). The
#   <sys/socket.h> of IRIX declares struct cmsghdr always, but outside
#   the XPG5 mode (_XOPEN_SOURCE) its struct msghdr is the old one of
#   4.3BSD, where msg_control is a macro for msg_accrights: configure
#   would find cmsghdr and enable it, and uds_sendfd would then give the
#   old sendmsg() a cmsghdr as "access rights". A sendmsg() on an AF_UNIX
#   socket with SCM_RIGHTS that does not hold whole descriptors PANICS
#   the IRIX 6.5.30 kernel (unp_internalize). The test fdpassing (gmake
#   check) does exactly that. Without it, assuan_sendfd returns
#   GPG_ERR_NOT_IMPLEMENTED; GnuPG is built without keyboxd, the only
#   part of it that needs descriptor passing (brim_gnupg).
# --with-libgpg-error-prefix: gpgrt-config of the overlay when
#   brim_libgpg_error is not installed (pfx).
ac_cv_member_struct_cmsghdr_cmsg_len=no \
CC="c99 -n32" CFLAGS="$F" CPPFLAGS="-I$OV/include -I$B/include" \
LDFLAGS="-L$OV/lib32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --mandir=$B/share/man \
	--disable-static --disable-dependency-tracking --disable-silent-rules \
	--with-libgpg-error-prefix=`pfx brim_libgpg_error` \
	> $W/configure.out 2>&1 || { tail -30 $W/configure.out >&2; exit 1; }
egrep -i '^checking (for struct cmsghdr|for GPG Error|host system)|descriptor' $W/configure.out || true
fi
# the second safety: abort if descriptor passing was enabled all the same
if egrep '^#define USE_DESCRIPTOR_PASSING' config.h > /dev/null; then
	echo "build.sh: descriptor passing is enabled: it panics the IRIX kernel" >&2
	exit 1
fi
if egrep '^TESTS = .*fdpassing' tests/Makefile > /dev/null; then
	echo "build.sh: the test fdpassing is enabled: it panics the IRIX kernel" >&2
	exit 1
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

mkdir -p src/brim_libassuan
cp $D/dl/libassuan-$V.tar.bz2 src/brim_libassuan/
if [ -f $K/libassuan-$V-irix.patch ]; then cp $K/libassuan-$V-irix.patch src/brim_libassuan/; fi
cd $S
find . \( -type f -o -type l \) -print | sort
