#!/bin/sh
# build.sh: build ntbTLS 0.3.2 (the small TLS 1.2 client library of
# GnuPG, on libgcrypt and libksba: dirmngr fetches keys over HTTPS and
# hkps with it) for brim_ntbtls with MIPSpro, against
# brim_libgpg_error, brim_libgcrypt and brim_libksba (installed, or their
# stages through tools/overlay.sh), and install it in stage/brim_ntbtls.
# ntbTLS has no test suite: its client (ntbtls-cli, not installed) asks
# a page of a local LibreSSL server (openssl s_server -www, ECDSA P-256
# certificate) over TLS 1.2.
# "build.sh again": go on in the tree of the last run.
set -e
V=0.3.2
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_ntbtls
S=$D/stage/brim_ntbtls
B=/usr/brimbelle
W=$D/build/ntbtls
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
OVERLAY="brim_libgpg_error brim_libgcrypt brim_libksba"
. $D/tools/overlay.sh
pfx() { case " $OVUSED " in *" $1 "*) echo $OV ;; *) echo $B ;; esac; }
# MIPSpro, as the other GnuPG packages (see brim_libgpg_error)
F="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196,1189"

if [ "$1" = again ] && [ -f $W/ntbtls-$V/config.status ]; then
	cd $W/ntbtls-$V
else
rm -rf $W
mkdir -p $W
cd $W
bunzip2 -c $D/dl/ntbtls-$V.tar.bz2 | tar xf -
cd ntbtls-$V
if [ -f $K/ntbtls-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/ntbtls-$V-irix.patch
	find . -name "*.orig" -print | xargs rm -f
fi
CC="c99 -n32" CFLAGS="$F" CPPFLAGS="-I$OV/include -I$B/include" \
LDFLAGS="-L$OV/lib32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --mandir=$B/share/man \
	--disable-static --disable-dependency-tracking --disable-silent-rules \
	--with-libgpg-error-prefix=`pfx brim_libgpg_error` \
	--with-libgcrypt-prefix=`pfx brim_libgcrypt` \
	--with-libksba-prefix=`pfx brim_libksba` --with-zlib=$B \
	> $W/configure.out 2>&1 || { tail -30 $W/configure.out >&2; exit 1; }
egrep '^checking (for GPG Error|for LIBGCRYPT|for KSBA|for zlib|host system)' $W/configure.out || true
fi

if gmake > $W/make.log 2>&1; then :; else
	egrep 'error:|c99: ERROR|Error [0-9]|\*\*\*' $W/make.log | sort | uniq -c | sed 30q >&2
	tail -25 $W/make.log >&2
	exit 1
fi
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`"
egrep 'cc-[0-9]+ c99: WARNING' $W/make.log | sed 's/.*\(cc-[0-9]*\) c99: WARNING File = \([^,]*\),.*/\1 \2/' | sort | uniq -c | sort -rn | sed 40q || true
CLI=$W/ntbtls-$V/src/ntbtls-cli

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

# the client of the build, linked to the staged library (rld: the stage
# first), against a local LibreSSL server; the server ends after 40 s
# (its stdin) in any case. A GET: openssl s_server -www answers no other
# request (a HEAD waits for ever).
mkdir -p $W/t
cd $W/t
rm -f k.pem c.pem
openssl ecparam -name prime256v1 -genkey -noout -out k.pem
openssl req -x509 -new -key k.pem -out c.pem -days 2 -subj /CN=localhost
port=18443
(sleep 40) | openssl s_server -accept $port -cert c.pem -key k.pem -www \
	> server.out 2>&1 &
spid=$!
sleep 3
(
_RLDN32_ROOT=$S:$OVROOT:/
export _RLDN32_ROOT
perl -e 'alarm 60; exec @ARGV' $CLI --verbose --port $port localhost
) > cli.out 2>&1 || true
kill $spid 2>/dev/null || true
sed 40q cli.out
egrep '^HTTP/1\.[01] 200' cli.out > /dev/null ||
	{ echo "build.sh: ntbtls-cli got no page from the server" >&2; sed 10q server.out >&2; exit 1; }

cd $S$B
mkdir -p src/brim_ntbtls
cp $D/dl/ntbtls-$V.tar.bz2 src/brim_ntbtls/
if [ -f $K/ntbtls-$V-irix.patch ]; then cp $K/ntbtls-$V-irix.patch src/brim_ntbtls/; fi
cd $S
find . \( -type f -o -type l \) -print | sort
