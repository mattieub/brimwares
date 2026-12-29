#!/bin/sh
# build.sh: build libgpg-error 1.62 (the error codes and the runtime
# library, gpgrt, of GnuPG and its libraries) for brim_libgpg_error with
# MIPSpro, and install it in stage/brim_libgpg_error; run
# its tests (gmake check) and a test of the staged gpg-error tool and
# library (gpgetest.c).
# The first of the GnuPG packages: libgpg-error, npth, libassuan,
# libksba, libgcrypt, ntbtls, pinentry, gnupg.
# "build.sh again": go on in the tree of the last run.
set -e
V=1.62
D=${BRIM:-$HOME/brimbelle}
# the compilers write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libgpg_error
S=$D/stage/brim_libgpg_error
B=/usr/brimbelle
W=$D/build/libgpg-error
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
OV=${OVROOT:-$D/build/overlay}$B
# MIPSpro, for all the GnuPG packages (brimbelle: MIPSpro first). Their
#   sources were checked with tools/mipspro (README): no designated
#   initializer in an array of aggregates is built (bug 1: only in the
#   libdns of dirmngr, which brim_gnupg leaves out), no ! on a (bool)
#   cast (bug 2), no automatic array set from a string that begins with
#   NUL (bug 5), no structure copied through a restrict pointer (bug 6).
#   The optimizer bugs at -O2 (3, 4) have no finder: the test suites.
# -D_SGI_MP_SOURCE: errno is (*__oserror()), the errno of the thread, as
#   in every brimbelle program (libgpg-error takes the locks of libpthread
#   in threaded programs).
# -diag_error 1035,1196,1189: #error, implicit declarations and the "\e"
#   escape of GNU C (read as "e") are errors.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# -OPT:IEEE_NaN_inf=ON: comparisons with NaN and infinity as IEEE 754
#   says, as in every brimbelle library.
F="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196,1189"

if [ "$1" = again ] && [ -f $W/libgpg-error-$V/config.status ]; then
	cd $W/libgpg-error-$V
else
rm -rf $W
mkdir -p $W
cd $W
bunzip2 -c $D/dl/libgpg-error-$V.tar.bz2 | tar xf -
cd libgpg-error-$V
# gpgrt-config (installed: the configure scripts of the packages that use
# libgpg-error run it) and gpg-error-config-test.sh use $( ), which the
# sh of IRIX knows only with _XPG=1: they run with brim_bash. Their first
# line is #!@INSTALLSHELLPATH@, which configure sets to /bin/sh but on
# Solaris (/usr/xpg4/bin/sh, for the same reason).
for f in src/gpgrt-config.in src/gpg-error-config-test.sh.in; do
	sed '1s|^#!@INSTALLSHELLPATH@$|#!/usr/brimbelle/bin/bash|' $f > $f.new
	mv $f.new $f
done
if [ -f $K/libgpg-error-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/libgpg-error-$V-irix.patch
	find . -name "*.orig" -print | xargs rm -f
fi
# --disable-languages: no bindings (Common Lisp).
# The documentation is built for yat2m, the maker of the manual pages of
#   GnuPG (brim_gnupg needs it), and the page of gpgrt-config; the info
#   manual is not shipped (no info reader in brimbelle: tools/stagecheck.sh
#   removes share/info).
# The translations (fr...) through the libintl of brim_gettext.
# ac_cv_func_getdents64=no: IRIX has getdents64(), but the code that uses
#   it (the highest open descriptor, before a spawn) reads /proc/self/fd
#   with O_DIRECTORY, both of Linux: getrlimit() instead.
ac_cv_func_getdents64=no \
CC="c99 -n32" CFLAGS="$F" CPPFLAGS="-I$B/include" \
LDFLAGS="-L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --mandir=$B/share/man \
	--disable-static --disable-dependency-tracking --disable-silent-rules \
	--disable-languages \
	> $W/configure.out 2>&1 || { tail -30 $W/configure.out >&2; exit 1; }
egrep '^checking (for pthread|whether NLS|for libintl|for iconv|host system)' $W/configure.out || true
fi

if gmake > $W/make.log 2>&1; then :; else
	egrep 'error:|c99: ERROR|Error [0-9]|\*\*\*' $W/make.log | sort | uniq -c | sed 30q >&2
	tail -25 $W/make.log >&2
	exit 1
fi
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`"
egrep 'cc-[0-9]+ c99: WARNING' $W/make.log | sed 's/.*\(cc-[0-9]*\) c99: WARNING File = \([^,]*\),.*/\1 \2/' | sort | uniq -c | sort -rn | sed 40q || true
# the lock object generated for this system (no prebuilt header for IRIX)
egrep -n 'GPGRT_LOCK_INITIALIZER|_gpgrt_lock_t' src/lock-obj-pub.native.h 2>/dev/null | sed 6q || true

if [ -z "$NOCHECK" ]; then
	if gmake check > $W/check.log 2>&1; then echo "gmake check: PASS"; else echo "gmake check: FAIL"; fi
	egrep '^(PASS|FAIL|ERROR|SKIP|XFAIL|XPASS|# )' $W/check.log | sort | uniq -c | sort -rn | sed 30q || true
	egrep '^(FAIL|ERROR)' $W/check.log | sed 20q || true
fi

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -30 $W/install.log >&2; exit 1; }
. $D/tools/stagecheck.sh

# the staged library and tool: error codes, their strings in English and
# in French (the libintl of brim_gettext, fr_FR.ISO8859-15), the version,
# an estream printf, the flush of estream at exit (the library initialized
# when it is loaded: -Wl,-init,gpg_err_init, see the patch), the
# gpgrt-config and the yat2m of the stage
mkdir -p $W/t
cd $W/t
c99 -n32 -mips4 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196,1189 -I$S$B/include -I$B/include -o gpgetest $K/gpgetest.c \
	-L$S$B/lib32 -L$B/lib32 -lgpg-error -lintl -Wl,-rpath,$B/lib32 > cc.out 2>&1 || { cat cc.out >&2; exit 1; }
(
_RLDN32_ROOT=$S:/
export _RLDN32_ROOT
# the translations of the stage: LOCALEDIR, built into the library, is
# the directory of the installed package
LC_ALL=fr_FR.ISO8859-15 ./gpgetest $S$B/share/locale
$S$B/bin/gpg-error GPG_ERR_BAD_SIGNATURE
$S$B/bin/gpgrt-config --libdir=$S$B/lib32 --modversion gpg-error
$S$B/bin/yat2m --version | sed 1q
) > gpgetest.out 2>&1 || { cat gpgetest.out >&2; exit 1; }
cat gpgetest.out
egrep '^all passed$' gpgetest.out > /dev/null &&
	egrep '^8 = \(0, 8\) = \(GPG_ERR_SOURCE_UNKNOWN, GPG_ERR_BAD_SIGNATURE\) = \(Unspecified source, Bad signature\)$' gpgetest.out > /dev/null &&
	egrep "^fr: Mauvaise signature\$" gpgetest.out > /dev/null &&
	egrep '^estream: flushed at exit$' gpgetest.out > /dev/null &&
	egrep "^yat2m .*$V" gpgetest.out > /dev/null &&
	egrep "^$V\$" gpgetest.out > /dev/null ||
	{ echo "build.sh: the test of the staged library failed" >&2; exit 1; }

cd $S$B
mkdir -p src/brim_libgpg_error
cp $D/dl/libgpg-error-$V.tar.bz2 $K/gpgetest.c src/brim_libgpg_error/
if [ -f $K/libgpg-error-$V-irix.patch ]; then cp $K/libgpg-error-$V-irix.patch src/brim_libgpg_error/; fi
cd $S
find . \( -type f -o -type l \) -print | sort | egrep -v '/locale/'
echo "`find . -type f -print | egrep -c '/locale/' || true` translations"
