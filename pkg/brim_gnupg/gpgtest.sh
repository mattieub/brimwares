#!/bin/sh
# gpgtest.sh [STAGE]: a test of GnuPG (brim_gnupg), the installed one, or
# that of a stage (STAGE/usr/brimbelle/bin): its programs, libraries and
# those of the overlay (OVROOT, else build/overlay) then go first (rld).
# - gpgv on real signatures: the 8 GnuPG archives of dl/ (with the release
#   keys of GnuPG, g10/distsigkey.gpg of the sources), and automake 1.20
#   (with gnu-keyring.gpg of ftp.gnu.org; the key of its announcement);
# - in a new home directory (gpg-agent started by gpg, no passphrase
#   asked: loopback): a key made (Ed25519 + Curve25519), a detached
#   signature checked, then refused on a changed file; an encryption to
#   that key and its decryption; a symmetric encryption, refused with a
#   wrong passphrase; the messages in French (fr_FR.ISO8859-15; for a
#   stage, the catalog of the stage, by a gpgconf.ctl: see below);
# - gpg-agent stopped at the end, whatever happens.
# No set -e: each failure is counted; exits 1 on a failure.
D=${BRIM:-$HOME/brimbelle}
B=/usr/brimbelle
R=$1
P=$R$B/bin
T=$D/build/gnupg/gpgtest
H=$T/home
fail=0
if [ -n "$R" ]; then
	_RLDN32_ROOT=$R:${OVROOT:-$D/build/overlay}:/
	export _RLDN32_ROOT
fi
rm -rf $T
mkdir -p $H
chmod 700 $H
cd $T || exit 1
# the sources of GnuPG unpacked by build.sh, for g10/distsigkey.gpg
DK=`ls $D/build/gnupg/gnupg-*/g10/distsigkey.gpg 2>/dev/null | sed 1q`
[ -n "$DK" ] || DK=$B/share/gnupg/distsigkey.gpg

ok() { echo "$1: ok"; }
bad() { echo "$1: FAILED"; fail=1; }
# gpgs ARGS: gpg in the test home, with the staged gpg-agent and dirmngr
gpgs() {
	perl -e 'alarm 300; exec @ARGV' $P/gpg --homedir $H --batch --no-tty \
		--agent-program $P/gpg-agent --dirmngr-program $P/dirmngr "$@"
}

$P/gpg --version | sed 2q

# gpgv on the archives of the GnuPG packages: each with a good signature
# (GOODSIG and VALIDSIG on the status output) by a key of distsigkey.gpg
for f in libgpg-error-1.62 npth-1.8 libassuan-3.0.2 libksba-1.9.2 \
    libgcrypt-1.12.5 ntbtls-0.3.2 pinentry-1.3.3 gnupg-2.5.24; do
	a=$D/dl/$f.tar.bz2
	perl -e 'alarm 120; exec @ARGV' $P/gpgv --status-fd 1 --keyring $DK $a.sig $a \
		> gpgv-$f.out 2>&1
	if egrep '^\[GNUPG:\] GOODSIG' gpgv-$f.out > /dev/null &&
	    egrep '^\[GNUPG:\] VALIDSIG' gpgv-$f.out > /dev/null; then
		ok "gpgv $f.tar.bz2 (`egrep '^\[GNUPG:\] GOODSIG' gpgv-$f.out | cut -d' ' -f4-`)"
	else
		bad "gpgv $f.tar.bz2"; sed 5q gpgv-$f.out
	fi
done
# automake 1.20, signed by the key of its announcement on
# autotools-announce (6C22 2EA6 B2BD 216A A406 516A C868 F0B6 DE38 409D)
a=$D/dl/automake-1.20.tar.xz
perl -e 'alarm 120; exec @ARGV' $P/gpgv --status-fd 1 --keyring $D/dl/gnu-keyring.gpg $a.sig $a \
	> gpgv-automake.out 2>&1
if egrep '^\[GNUPG:\] GOODSIG' gpgv-automake.out > /dev/null &&
    egrep '^\[GNUPG:\] VALIDSIG .* 6C222EA6B2BD216AA406516AC868F0B6DE38409D$' gpgv-automake.out > /dev/null; then
	ok "gpgv automake-1.20.tar.xz (`egrep '^\[GNUPG:\] GOODSIG' gpgv-automake.out | cut -d' ' -f4-`)"
else
	bad "gpgv automake-1.20.tar.xz"; sed 8q gpgv-automake.out
fi

# a key, without passphrase
gpgs --pinentry-mode loopback --passphrase '' \
	--quick-gen-key 'Brim Test <test@brimbelle.invalid>' future-default default 1d \
	> keygen.out 2>&1
if gpgs --list-secret-keys --with-colons 2>/dev/null | egrep '^sec:u:255:22:' > /dev/null &&
    gpgs --list-keys --with-colons 2>/dev/null | egrep '^sub:u:255:18:' > /dev/null; then
	ok "key made (Ed25519, Curve25519)"
else
	bad "key made"; sed 8q keygen.out
fi

# a detached signature, checked, then refused on a changed file
echo "Le café de l'Octane, été 2026." > m.txt
gpgs --pinentry-mode loopback --passphrase '' -u test@brimbelle.invalid \
	--armor --detach-sign -o m.txt.asc m.txt > sign.out 2>&1
gpgs --status-fd 1 --verify m.txt.asc m.txt > verify.out 2>&1
if egrep '^\[GNUPG:\] GOODSIG' verify.out > /dev/null; then ok "signature checked"; else
	bad "signature checked"; sed 8q sign.out; sed 8q verify.out
fi
# the messages in French, converted from the UTF-8 of the catalog to
# ISO 8859-15 (the guillemet and its no-break space: 0xab 0xa0). gpg
# reads its catalogs in LOCALEDIR (/usr/brimbelle/share/locale), or in
# ROOTDIR/share/locale when a gpgconf.ctl beside gpgconf gives a
# rootdir; IRIX has no /proc link to the running program, so GnuPG looks
# for gpgconf.ctl in $GNUPG_BUILD_ROOT/bin (as for its own tests): for a
# stage, one made here, outside the stage, gives the stage as rootdir.
if [ -n "$R" ]; then
	mkdir -p $T/ctl/bin
	echo "rootdir=$R$B" > $T/ctl/bin/gpgconf.ctl
	GNUPG_BUILD_ROOT=$T/ctl LC_ALL=fr_FR.ISO8859-15 gpgs --verify m.txt.asc m.txt > verify-fr.out 2>&1
else
	LC_ALL=fr_FR.ISO8859-15 gpgs --verify m.txt.asc m.txt > verify-fr.out 2>&1
fi
if perl -ne '$f = 1 if /Bonne signature de \xab\xa0Brim Test/; END { exit !$f }' verify-fr.out; then
	ok "messages in French"
else
	bad "messages in French"; sed 6q verify-fr.out
fi
echo "Le thé de l'Octane." > m2.txt
gpgs --status-fd 1 --verify m.txt.asc m2.txt > verify2.out 2>&1
if egrep '^\[GNUPG:\] BADSIG' verify2.out > /dev/null; then ok "signature refused on a changed file"; else
	bad "signature refused on a changed file"; sed 8q verify2.out
fi

# encryption to the key, and decryption
gpgs --trust-model always -r test@brimbelle.invalid --armor -e -o m.asc m.txt > enc.out 2>&1
gpgs --pinentry-mode loopback --passphrase '' -d -o m.dec m.asc > dec.out 2>&1
if cmp -s m.txt m.dec; then ok "encryption and decryption"; else
	bad "encryption and decryption"; sed 5q enc.out; sed 5q dec.out
fi

# symmetric encryption; a wrong passphrase is refused
gpgs --pinentry-mode loopback --passphrase 'brimbelle' -c -o s.gpg m.txt > sym.out 2>&1
gpgs --pinentry-mode loopback --passphrase 'brimbelle' -d -o s.dec s.gpg > symd.out 2>&1
if cmp -s m.txt s.dec; then ok "symmetric encryption"; else
	bad "symmetric encryption"; sed 5q sym.out; sed 5q symd.out
fi
rm -f s.bad
if gpgs --pinentry-mode loopback --passphrase 'wrong' -d -o s.bad s.gpg > symw.out 2>&1; then
	bad "wrong passphrase refused"
elif [ -s s.bad ]; then
	bad "wrong passphrase refused (output written)"
else
	ok "wrong passphrase refused"
fi

# gpg-agent stopped: its pid, then KILLAGENT, then the pid must be gone
apid=`perl -e 'alarm 30; exec @ARGV' $P/gpg-connect-agent --homedir $H --no-autostart \
	'GETINFO pid' /bye 2>/dev/null | awk '$1 == "D" { print $2 }'`
perl -e 'alarm 30; exec @ARGV' $P/gpg-connect-agent --homedir $H --no-autostart \
	KILLAGENT /bye > /dev/null 2>&1
if [ -n "$apid" ]; then
	sleep 3
	if kill -0 $apid 2>/dev/null; then
		echo "gpg-agent $apid still there: killed"; kill $apid; sleep 2; kill -9 $apid 2>/dev/null
		fail=1
	else
		ok "gpg-agent stopped (pid $apid)"
	fi
else
	echo "gpg-agent: no pid (not running)"
fi
if [ -f core ] || [ -f $H/core ]; then echo "core file in $T"; fail=1; fi
if [ $fail = 0 ]; then echo "gpgtest.sh: all passed"; else echo "gpgtest.sh: FAILED"; exit 1; fi
