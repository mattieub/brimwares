#!/bin/sh
# build.sh: build GnuPG 2.5.24 (gpg, gpgv, gpgsm, gpg-agent, dirmngr,
# gpgconf, gpg-connect-agent, gpgtar, gpg-wks-client...) for brim_gnupg
# with MIPSpro, against brim_libgpg_error, brim_npth,
# brim_libassuan, brim_libksba, brim_libgcrypt and brim_ntbtls
# (installed, or their stages through tools/overlay.sh), brim_sqlite,
# brim_zlib, brim_bzip2, brim_readline and brim_gettext, and install it
# in stage/brim_gnupg; run its tests (gmake check: the OpenPGP and CMS
# suites, run by gpgscm) unless NOCHECK is set, and a test of the staged
# programs (gpgtest.sh).
# "build.sh again": go on in the tree of the last run.
set -e
V=2.5.24
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_gnupg
S=$D/stage/brim_gnupg
B=/usr/brimbelle
W=$D/build/gnupg
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
OVERLAY="brim_libgpg_error brim_npth brim_libassuan brim_libksba brim_libgcrypt brim_ntbtls brim_pinentry"
. $D/tools/overlay.sh
pfx() { case " $OVUSED " in *" $1 "*) echo $OV ;; *) echo $B ;; esac; }
# MIPSpro, as the other GnuPG packages (see brim_libgpg_error)
F="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196,1189"

if [ "$1" = again ] && [ -f $W/gnupg-$V/config.status ]; then
	cd $W/gnupg-$V
else
rm -rf $W
mkdir -p $W
cd $W
bunzip2 -c $D/dl/gnupg-$V.tar.bz2 | tar xf -
cd gnupg-$V
if [ -f $K/gnupg-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/gnupg-$V-irix.patch
	find . -name "*.orig" -print | xargs rm -f
fi
# --disable-keyboxd: the key database daemon gets the data of gpg through
#   a descriptor passed over its socket (kbx/kbx-client-util.c,
#   assuan_sendfd), and brim_libassuan has no descriptor passing (it
#   panics the IRIX kernel: see brim_libassuan). Without keyboxd, gpg
#   keeps its keys in pubring.kbx in the home directory, as GnuPG 2.2 did,
#   and does not write use-keyboxd into a new common.conf.
# --disable-scdaemon, --disable-card-support, --disable-tpm2d: no smart
#   cards (no libusb nor PC/SC on IRIX) nor TPM.
# --disable-ldap: no OpenLDAP in brimbelle; keyservers over hkp/hkps.
# --disable-libdns: the DNS resolver built into dirmngr (SRV records of
#   keyserver pools) is not tried on IRIX: dirmngr uses getaddrinfo().
# --with-default-trust-store-file: the certificates of brim_libressl, for
#   the TLS of dirmngr (ntbTLS: https and hkps).
# --with-pinentry-pgm: pinentry of brim_pinentry (curses, tty).
CC="c99 -n32" CFLAGS="$F" CPPFLAGS="-I$OV/include -I$B/include" \
LDFLAGS="-L$OV/lib32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --mandir=$B/share/man \
	--sysconfdir=$B/etc --localstatedir=$B/var \
	--disable-dependency-tracking --disable-silent-rules \
	--with-libgpg-error-prefix=`pfx brim_libgpg_error` \
	--with-libgcrypt-prefix=`pfx brim_libgcrypt` \
	--with-libassuan-prefix=`pfx brim_libassuan` \
	--with-libksba-prefix=`pfx brim_libksba` \
	--with-npth-prefix=`pfx brim_npth` \
	--with-ntbtls-prefix=`pfx brim_ntbtls` \
	--disable-keyboxd --disable-scdaemon --disable-card-support \
	--disable-ccid-driver --disable-tpm2d --disable-ldap --disable-libdns \
	--disable-gnutls \
	--with-default-trust-store-file=$B/etc/ssl/cert.pem \
	--with-pinentry-pgm=$B/bin/pinentry \
	--with-zlib=$B --with-bzip2=$B --with-readline=$B \
	--with-libiconv-prefix=$B --with-libintl-prefix=$B \
	> $W/configure.out 2>&1 || { tail -30 $W/configure.out >&2; exit 1; }
sed -n '/GnuPG v/,$p' $W/configure.out | sed 40q
fi

if gmake > $W/make.log 2>&1; then :; else
	egrep 'error:|c99: ERROR|Error [0-9]|\*\*\*' $W/make.log | sort | uniq -c | sed 30q >&2
	tail -25 $W/make.log >&2
	exit 1
fi
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`"
egrep 'cc-[0-9]+ c99: WARNING' $W/make.log | sed 's/.*\(cc-[0-9]*\) c99: WARNING File = \([^,]*\),.*/\1 \2/' | sort | uniq -c | sort -rn | sed 40q || true

if [ -z "$NOCHECK" ]; then
	# the test suites run gpg-agent, dirmngr and the programs of the build
	# tree (gpgscm); rld takes the staged libraries first.
	# Their agents make their sockets in the temporary home directories of
	# the tests, TMPDIR/gpgscm-DATE-TEST-XXXXXX (IRIX has no /run/user for
	# them): the name of a Unix socket has at most 107 bytes (sun_path),
	# and the longest (S.gpg-agent.browser, import-revocation-certificate)
	# takes 80 more than TMPDIR, too many under build/tmp
	# (decrypt-session-key and decrypt-unwrap-verify failed, their agent
	# did not start): the tests take a short TMPDIR in the home directory,
	# removed afterwards.
	GT=$HOME/.gpgt
	[ `echo $GT | awk '{ print length($0) }'` -le 27 ] ||
		{ echo "build.sh: $GT: too long for the sockets of the tests (27 bytes at most)" >&2; exit 1; }
	rm -rf $GT
	mkdir -p $GT
	(
	_RLDN32_ROOT=$OVROOT:/
	TMPDIR=$GT
	export _RLDN32_ROOT TMPDIR
	if gmake check > $W/check.log 2>&1; then echo "gmake check: PASS"; else echo "gmake check: FAIL"; fi
	)
	rm -rf $GT
	egrep '^(PASS|FAIL|ERROR|SKIP|XFAIL|XPASS|# )' $W/check.log | sed 's/:.*//' | sort | uniq -c | sort -rn | sed 30q || true
	egrep '^(FAIL|ERROR)' $W/check.log | sed 30q || true
	egrep -i 'tests? (passed|failed|skipped)|^[0-9]+ tests' $W/check.log | sed 20q || true
fi

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -30 $W/install.log >&2; exit 1; }
# not installed: sbin/applygnupgdefaults (gpgconf --apply-defaults for
# each user, run by root), written for GNU/Linux: su -l -s, mktemp(1),
# /etc/gnupg/gpgconf.conf and /etc/shells, which IRIX has not (the
# configuration of brimbelle is in /usr/brimbelle/etc/gnupg); and
# bin/gpg-authcode-sign.sh, which signs Windows programs (Authenticode,
# with osslsigncode).
# share/doc/gnupg/examples/scd-event and share/man/man1/scdaemon.1: the
# sample event script and the manual page of scdaemon, which brim_gnupg
# leaves out (the script uses $( ), too).
# sbin/addgnupghome (a new ~/.gnupg from /etc/skel/.gnupg, run by root)
# uses $( ), which the sh of IRIX knows only with _XPG=1: brim_bash.
cd $S$B
rm -f sbin/applygnupgdefaults bin/gpg-authcode-sign.sh share/man/man8/applygnupgdefaults.8 \
	share/doc/gnupg/examples/scd-event share/man/man1/scdaemon.1
sed '1s|^#!/bin/sh$|#!/usr/brimbelle/bin/bash|' sbin/addgnupghome > sbin/addgnupghome.new
mv sbin/addgnupghome.new sbin/addgnupghome
chmod 755 sbin/addgnupghome
. $D/tools/stagecheck.sh

# the staged programs (gpgtest.sh): keys made, signatures, encryption,
# and gpgv on the signatures of real sources
sh $K/gpgtest.sh $S

cd $S$B
mkdir -p src/brim_gnupg
cp $D/dl/gnupg-$V.tar.bz2 $K/gpgtest.sh src/brim_gnupg/
if [ -f $K/gnupg-$V-irix.patch ]; then cp $K/gnupg-$V-irix.patch src/brim_gnupg/; fi
cd $S
find . \( -type f -o -type l \) -print | sort | egrep -v '/locale/|/share/doc/'
echo "`find . -type f -print | egrep -c '/locale/' || true` translations"
