#!/bin/sh
# build.sh: build pkgconf 2.5.1 for brim_pkgconf with MIPSpro, brim_bash
# and brim_gmake, and install it in stage/brim_pkgconf.
# CHECK=1 also runs the test suite, with tools/atf-lite.sh in place of
# ATF and kyua (results in build/pkgconf/check.log).
set -e
V=2.5.1
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_pkgconf
S=$D/stage/brim_pkgconf
B=/usr/brimbelle
W=$D/build/pkgconf
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/pkgconf-$V.tar.gz | tar xf -
cd pkgconf-$V
# readlinkat/O_DIRECTORY and %zu (Mattieu's patch); vsnprintf(NULL, 0),
# the visibility attribute and nested compound literals under MIPSpro
patch -p1 -s < $K/pkgconf-$V-irix.patch
find . -name '*.orig' -print | xargs rm -f

# libgen: dirname() and basename() are there on IRIX.
# --disable-shared: libtool cannot relink the programs against a shared
# libpkgconf installed with DESTDIR on IRIX; pkgconf is self-contained.
LIBS=-lgen CC=c99 CFLAGS="-n32 -mips4 -O2 -diag_error 1035,1196" \
LDFLAGS=-n32 bash ./configure --prefix=$B --libdir=$B/lib32 \
	--disable-dependency-tracking --disable-shared \
	--with-pkg-config-dir=$B/lib32/pkgconfig:$B/share/pkgconfig \
	--with-system-libdir=/usr/lib32 --with-system-includedir=/usr/include
gmake

if [ -n "$CHECK" ]; then
	# the test programs that tests/Kyuafile lists
	(cd tests && $D/tools/atf-lite.sh basic.sh requires.sh regress.sh \
		parser.sh sysroot.sh conflicts.sh version.sh framework.sh \
		provides.sh symlink.sh) > $W/check.log 2>&1 || true
	grep '^FAIL' $W/check.log || true
	tail -1 $W/check.log
fi

rm -rf $S
gmake install DESTDIR=$S
cd $S$B
rm -rf share/doc lib32/libpkgconf.la
/usr/bin/strip bin/pkgconf bin/bomtool
ln -s pkgconf bin/pkg-config
echo ".so man1/pkgconf.1" > share/man/man1/pkg-config.1
chmod 644 share/man/man1/pkg-config.1
mkdir -p src/brim_pkgconf
cp $D/dl/pkgconf-$V.tar.gz $K/pkgconf-$V-irix.patch src/brim_pkgconf/
