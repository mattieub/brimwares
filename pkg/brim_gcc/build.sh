#!/bin/sh
# build.sh: build GCC 4.7.4 (C, C++) and GNU binutils 2.23.1 (without ld
# and strip) for brim_gcc, prefix /usr/brimbelle/gcc-4.7, and install them
# in stage/brim_gcc. GMP, MPFR and MPC are built static in build/gcc-deps
# and linked into cc1/cc1plus: nothing of them is shipped.
#
# Host compiler: the Nekoware gcc 4.7.1 (build time only), one stage
# (--disable-bootstrap). GNU bash, gmake, bzip2 from Nekoware at build
# time only. The result needs no Nekoware: libgcc, libstdc++ and libgomp
# are static (--disable-shared), and the linker is the IRIX ld.
# Both multilibs are built: n32 (default, lib32) and 64 (-mabi=64, lib64).
#
# Steps can be run alone: build.sh deps|binutils|gcc|install (default all).
# CHECK=1 also runs the GMP, MPFR and MPC test suites.
set -e
V=4.7.4
BV=2.23.1
GMP=gmp-5.1.3
MPFR=mpfr-3.1.6
MPC=mpc-1.0.3
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_gcc
S=$D/stage/brim_gcc
P=/usr/brimbelle/gcc-4.7
W=$D/build/gcc
T=$W/deps
PATH=/usr/nekoware/gcc-4.7/bin:/usr/nekoware/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=/usr/nekoware/bin/bash; export CONFIG_SHELL
CC=gcc; CXX=g++; export CC CXX
STEP=${1:-all}

unpack() {	# unpack ARCHIVE into $W
	case $1 in
	*.bz2) bzip2 -dc $D/dl/$1 | gtar xf - -C $W ;;
	*.gz) gzip -dc $D/dl/$1 | gtar xf - -C $W ;;
	esac
}

deps() {
	rm -rf $T $W/$GMP $W/$MPFR $W/$MPC
	mkdir -p $T
	unpack $GMP.tar.bz2
	cd $W/$GMP
	ABI=n32 bash ./configure --prefix=$T --disable-shared --enable-static
	gmake
	if [ -n "$CHECK" ]; then gmake check > $W/gmp-check.log 2>&1; fi
	gmake install
	unpack $MPFR.tar.bz2
	cd $W/$MPFR
	bash ./configure --prefix=$T --disable-shared --enable-static --with-gmp=$T
	gmake
	if [ -n "$CHECK" ]; then gmake check > $W/mpfr-check.log 2>&1; fi
	gmake install
	unpack $MPC.tar.gz
	cd $W/$MPC
	bash ./configure --prefix=$T --disable-shared --enable-static \
		--with-gmp=$T --with-mpfr=$T
	gmake
	if [ -n "$CHECK" ]; then gmake check > $W/mpc-check.log 2>&1; fi
	gmake install
}

binutils() {
	rm -rf $W/binutils-$BV $W/bu-objs $W/bu-stage
	unpack binutils-$BV.tar.bz2
	mkdir $W/bu-objs
	cd $W/bu-objs
	# ld and gold: the IRIX ld is used (GNU ld is not usable on IRIX);
	# GNU strip is removed after the install (it damages IRIX objects)
	bash ../binutils-$BV/configure --prefix=$P --disable-nls \
		--disable-ld --disable-gold --disable-werror --without-docdir
	gmake
	gmake install DESTDIR=$W/bu-stage
	rm -f $W/bu-stage$P/bin/strip $W/bu-stage$P/mips-sgi-irix6.5/bin/strip \
		$W/bu-stage$P/share/man/man1/strip.1
}

gcc_build() {
	rm -rf $W/gcc-$V $W/gcc-objs
	unpack gcc-$V.tar.bz2
	cd $W/gcc-$V
	# IRIX names it _SC_NPROC_ONLN: libgomp would always use one thread
	/usr/sbin/patch -p0 < $K/gcc-$V-libgomp-irix.patch
	if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi
	mkdir $W/gcc-objs
	cd $W/gcc-objs
	# the assembler of this package is looked for in $P/mips-sgi-irix6.5/bin
	# at run time; at build time, the GNU as of Nekoware (same version)
	bash ../gcc-$V/configure --prefix=$P \
		--with-gmp=$T --with-mpfr=$T --with-mpc=$T \
		--with-gnu-as --without-gnu-ld --with-ld=/usr/bin/ld \
		--disable-bootstrap --disable-libssp --disable-nls --disable-lto \
		--disable-shared --enable-static --enable-threads=posix \
		--enable-libgomp --enable-obsolete --enable-checking=release \
		--enable-languages=c,c++ --with-arch=mips4 --with-abi=n32
	gmake
	# fixincl (run by mkheaders) calls the sed found at configure time,
	# GNU sed of the build PATH; the IRIX sed gives the same headers
	cd $W/gcc-objs/fixincludes
	sed 's|^#define SED_PROGRAM .*|#define SED_PROGRAM "/usr/bin/sed"|' config.h > config.h.n
	mv config.h.n config.h
	rm -f fixincl.o fixincl full-stamp
	gmake
}

install_stage() {
	rm -rf $S
	mkdir -p $S
	(cd $W/bu-stage && gtar cf - .) | (cd $S && gtar xf -)
	cd $W/gcc-objs
	gmake install DESTDIR=$S
	cd $S$P
	# documentation is on the web; info pages need GNU info
	rm -rf share/info share/man/man7 share/locale
	rm -f lib/*.la lib32/*.la
	find . -name '*.la' -print | xargs rm -f
	# libbfd and libopcodes are only for building binutils-based tools;
	# the gdb pretty-printers need a gdb with Python
	rm -f lib/libbfd.a lib/libopcodes.a include/ansidecl.h include/bfd.h \
		include/bfdlink.h include/dis-asm.h include/symcat.h \
		lib32/libstdc++.a-gdb.py lib64/libstdc++.a-gdb.py
	rm -rf share/gcc-$V
	# libiberty.a is the one built for the build compiler (its debug
	# information names Nekoware paths); nothing installed needs it
	rm -f lib32/libiberty.a lib64/libiberty.a
	# man pages of binutils tools that are not built for IRIX
	(cd share/man/man1 && rm -f dlltool.1 nlmconv.1 windmc.1 windres.1)
	# the IRIX strip, with -s: the plain strip keeps the DWARF sections
	# (paths of the build compiler). Never strip the archives.
	G=libexec/gcc/mips-sgi-irix6.5/$V
	for f in bin/* $G/cc1 $G/cc1plus $G/collect2 $G/lto-wrapper \
	    $G/install-tools/fixincl $G/plugin/gengtype; do
		/usr/bin/strip -s $f
	done
	# mkheaders (rebuilds include-fixed after an IRIX update) would run
	# fixinc.sh with the Nekoware bash; the IRIX sh gives the same headers
	sed 's|/usr/nekoware/bin/bash |/bin/sh |' $G/install-tools/mkheaders > $W/mkheaders
	cat $W/mkheaders > $G/install-tools/mkheaders
	rm -f $W/mkheaders
	# hard links become symbolic links (inst would ship each copy)
	cd bin
	for f in mips-sgi-irix6.5-*; do
		t=`echo $f | sed 's/^mips-sgi-irix6\.5-//; s/^gcc-'$V'$/gcc/; s/^c++$/g++/'`
		rm -f $f; ln -s $t $f
	done
	rm -f c++; ln -s g++ c++
	cd ../mips-sgi-irix6.5/bin
	for f in *; do rm -f $f; ln -s ../../bin/$f $f; done
	cd $S$P
	mkdir -p $S/usr/brimbelle/src/brim_gcc
	cp $D/dl/gcc-$V.tar.bz2 $D/dl/binutils-$BV.tar.bz2 $D/dl/$GMP.tar.bz2 \
		$D/dl/$MPFR.tar.bz2 $D/dl/$MPC.tar.gz $K/gcc-$V-libgomp-irix.patch \
		$S/usr/brimbelle/src/brim_gcc/
}

mkdir -p $W
case $STEP in
deps) deps ;;
binutils) binutils ;;
gcc) gcc_build ;;
install) install_stage ;;
all) deps; binutils; gcc_build; install_stage ;;
*) echo "usage: build.sh [deps|binutils|gcc|install|all]" >&2; exit 1 ;;
esac
