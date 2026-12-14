#!/bin/sh
# build.sh: build perl 5.44.0 for brim_perl with MIPSpro, the IRIX tools
# and brim_gmake, and install it in stage/brim_perl.
# CHECK=1 also runs the test suite (gmake test): output in
# build/perl/check.log.
set -e
V=5.44.0
D=${BRIM:-$HOME/brimbelle}
K=$D/pkg/brim_perl
S=$D/stage/brim_perl
B=/usr/brimbelle
W=$D/build/perl
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

rm -rf $W
mkdir -p $W/tmp
# the compilers (MIPSpro: /tmp) and the tests (File::Temp) write their
# temporary files in TMPDIR
TMPDIR=$W/tmp
export TMPDIR
cd $W
gzip -dc $D/dl/perl-$V.tar.gz | tar xf -
cd perl-$V
# the files of the archive are read-only: patch replaces them
patch -p1 -s < $K/perl-$V-mipspro-cbool.patch
patch -p1 -s < $K/perl-$V-irix-uintmax.patch
# IRIX: delete $ENV{X} left X="" (no unsetenv); the LC_ALL of the IRIX
# setlocale() made perl panic at start-up with LANG=fr_FR, en_GB...
patch -p1 -s < $K/perl-$V-irix-unsetenv.patch
patch -p1 -s < $K/perl-$V-irix-setlocale.patch
find . -name '*.orig' -print | xargs rm -f

# hints/irix_6.sh only applies when cc contains "cc -n32"; it adds -c99.
# archname: perl would name it after uname -m (IP30-irix-64int), but the
# package is for every MIPS IV system. libswanted: the default list has
# cl, the IRIX compression library (dmedia), which perl does not use.
# libpthread stays: on IRIX a module linked with a library that uses
# threads (libcrypto.so...) can only be loaded by a program linked with
# it. Config.pm keeps no name of the build system.
# glibpth: the default one adds /usr/local/lib and the o32 and 64-bit
# directories (/lib, /usr/lib, /lib64...) to libpth, where MakeMaker looks
# for the libraries of a module: libpth is only n32 directories.
sh Configure -des \
	-Dprefix=$B \
	-Dcc='cc -n32' \
	-Accflags='-mips4 -TARG:proc=r12000' \
	-Doptimize=-O2 \
	-Duse64bitint \
	-Darchname=irix-n32 \
	-Dlibswanted='pthread ndbm gdbm dbm db m c' \
	-Dman1dir=$B/share/man/man1 \
	-Dman3dir=$B/share/man/man3 \
	-Dlocincpth=$B/include \
	-Dloclibpth=$B/lib32 \
	-Dglibpth='/usr/lib32 /lib32' \
	-Uinstallusrbinperl \
	-Dmyhostname=localhost -Dmydomain=.localdomain \
	-Dcf_email=root@localhost -Dperladmin=root@localhost -Dcf_by=brimbelle
egrep "^(archname|cc|ccflags|optimize|libs|ivtype|libpth)=" config.sh
if egrep "^libpth=.*/(usr/local|usr/nekoware|lib64|lib[ '])" config.sh; then
	echo "build.sh: libpth is not only n32 directories"; exit 1
fi
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log; exit 1; }
./perl -Ilib -V | sed -n 1,12p
# the MIPSpro bug that the patch avoids: pp_not computes !SvTRUE(sv)
x=`./perl -e 'my ($t, $z) = (5, 0); print +(!$t ? 1 : 0), +(!$z ? 1 : 0)'`
echo "!5 !0 = $x (expected 01)"
[ "$x" = 01 ] || { echo "build.sh: ! is wrong (cBOOL)" >&2; exit 1; }

if [ -n "$CHECK" ]; then
	# t/io/perlio.t points TMPDIR to a missing directory to check that
	# PerlIO falls back to /tmp: skip those two tests (nothing of the
	# build goes to /tmp), and check afterwards
	chmod u+w t/io/perlio.t
	/usr/bin/perl -pi -e 's|unless \(-e .\/tmp.\);|if 1; # brimbelle: no /tmp|' t/io/perlio.t
	grep -n 'brimbelle: no /tmp' t/io/perlio.t
	touch $W/tmp/marker
	gmake test > $W/check.log 2>&1 < /dev/null || true
	tail -12 $W/check.log
	echo "files left in /tmp and /var/tmp:"
	find /tmp /var/tmp -user `id -un` -newer $W/tmp/marker -print 2> /dev/null || true
fi

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log; exit 1; }
cd $S$B
# perl and perl5.44.0 are hard links: inst would ship the file twice
rm bin/perl$V
ln -s perl bin/perl$V
/usr/bin/strip bin/perl
# the modules are installed read-only
find lib/perl5 -name '*.so' -print | xargs chmod u+w
# the IRIX strip only strips shared objects with -f
find lib/perl5 -name '*.so' -print | xargs /usr/bin/strip -f
mkdir -p src/brim_perl
cp $D/dl/perl-$V.tar.gz $K/perl-$V-mipspro-cbool.patch \
    $K/perl-$V-irix-uintmax.patch $K/perl-$V-irix-unsetenv.patch \
    $K/perl-$V-irix-setlocale.patch src/brim_perl/
