#!/bin/sh
# build.sh: build GCC 4.7.4 (C, C++) and GNU binutils 2.23.1 (without ld
# and strip) for brim_gcc, prefix /usr/brimbelle/gcc-4.7, and install them
# in stage/brim_gcc.
#
# GCC is bootstrapped in 3 stages from the installed brim_gcc (4.7.4-2):
# stage 1 is built by it, stage 2 by stage 1, stage 3 by stage 2, and the
# objects of stages 2 and 3 must be identical. GMP, MPFR and MPC are in
# the GCC tree: built at each stage and compared too, static, linked into
# cc1/cc1plus; nothing of them is shipped. binutils are then built by the
# new GCC. No Nekoware at build time: the tools are those of IRIX and of
# brimbelle (bash, gmake, sed, gtar, bzip2; dejagnu for the tests).
# The result needs no Nekoware: libgcc, libstdc++ and libgomp are static
# (--disable-shared), and the linker is the IRIX ld.
# Both multilibs are built: n32 (default, lib32) and 64 (-mabi=64, lib64).
#
# Steps can be run alone, in this order: build.sh gcc|install|depcheck|
# binutils|finish (default all). gcc ends with compare (stages 2 and 3
# compared again, fixincludes rebuilt), which can also be run alone on a
# built tree. CHECK=1 also runs the GMP, MPFR, MPC
# (depcheck) and binutils test suites. build.sh testsuite runs the GCC,
# libstdc++ and libgomp test suites (about a day); all does not run it.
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
B=/usr/brimbelle
P=$B/gcc-4.7
W=$D/build/gcc
O=$W/gcc-objs
# the gcc of the installed brim_gcc builds stage 1; configure finds its
# as in $P/mips-sgi-irix6.5/bin, where the new gcc will look for its own
PATH=$P/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash; export CONFIG_SHELL
CC=gcc; CXX=g++; export CC CXX
unset LD_LIBRARY_PATH LD_LIBRARYN32_PATH LD_LIBRARY64_PATH CPATH \
	C_INCLUDE_PATH CPLUS_INCLUDE_PATH LIBRARY_PATH GCC_EXEC_PREFIX \
	COMPILER_PATH
STEP=${1:-all}

unpack() {	# unpack ARCHIVE into $W
	case $1 in
	*.bz2) bzip2 -dc $D/dl/$1 | gtar xf - -C $W ;;
	*.gz) gzip -dc $D/dl/$1 | gtar xf - -C $W ;;
	esac
}

nekocheck() {	# DIR: no configure of DIR may have seen Nekoware
	L=`find $1 -name config.log -print | xargs egrep -l -i nekoware || true`
	if [ -n "$L" ]; then
		echo "build.sh: Nekoware in" $L >&2; exit 1
	fi
}

gcc_build() {
	rm -rf $W/gcc-$V $O $W/$GMP $W/$MPFR $W/$MPC
	unpack gcc-$V.tar.bz2
	# GMP, MPFR and MPC in the tree: bootstrapped with GCC
	unpack $GMP.tar.bz2; mv $W/$GMP $W/gcc-$V/gmp
	unpack $MPFR.tar.bz2; mv $W/$MPFR $W/gcc-$V/mpfr
	unpack $MPC.tar.gz; mv $W/$MPC $W/gcc-$V/mpc
	cd $W/gcc-$V
	# IRIX names it _SC_NPROC_ONLN: libgomp would always use one thread
	/usr/sbin/patch -p0 < $K/gcc-$V-libgomp-irix.patch
	# std::ctype<wchar_t>::is() and the IRIX classes of several bits
	/usr/sbin/patch -p0 < $K/gcc-$V-wctype-irix.patch
	# MPFR 3.1 has its sources in src/, which the configure of GCC 4.7
	# does not know (GCC 4.8 does)
	/usr/sbin/patch -p0 < $K/gcc-$V-mpfr-src.patch
	# -pthread also defines _SGI_MP_SOURCE: errno of the thread everywhere
	/usr/sbin/patch -p0 < $K/gcc-$V-pthread-irix.patch
	# GMP: <stdint.h> too, for uint_least32_t (the IRIX <inttypes.h> has
	# no int_least types outside the c99 mode of MIPSpro)
	/usr/sbin/patch -p0 < $K/gcc-$V-gmp-inttypes.patch
	if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi
	mkdir $O
	cd $O
	# --with-build-config=no: bootstrap-debug, the default, compares the
	# objects after strip, and the IRIX strip leaves ET_REL objects as
	# they are; stages 2 and 3 are both built with -g and compared whole
	# (cmp of IRIX, from byte 16). --with-local-prefix=$P: the include
	# directory of gcc itself, already searched; neither /usr/local/include
	# nor $B/include (zlib.h and iconv.h of brimbelle would hide those of
	# IRIX, without their libraries): as with the gcc of Nekoware, a
	# program gives its -I, -L and -rpath. --with-tune: the code is
	# scheduled for the R10000/R12000 unless -mtune is given; still MIPS IV.
	bash ../gcc-$V/configure --prefix=$P --with-local-prefix=$P \
		--with-gnu-as --without-gnu-ld --with-ld=/usr/bin/ld \
		--enable-bootstrap --with-build-config=no \
		--disable-libssp --disable-nls --disable-lto \
		--disable-shared --enable-static --enable-threads=posix \
		--enable-libgomp --enable-obsolete --enable-checking=release \
		--enable-languages=c,c++ --with-arch=mips4 --with-tune=r12000 \
		--with-abi=n32
	egrep "^(BUILD_CONFIG|do-compare|HOST_GMPLIBS|HOST_GMPINC) =" Makefile
	egrep "^BUILD_CONFIG = *\$" Makefile > /dev/null ||
		{ echo "build.sh: BUILD_CONFIG is not empty" >&2; exit 1; }
	egrep '^do-compare = cmp \$\$f1 \$\$f2 16 16$' Makefile > /dev/null ||
		{ echo "build.sh: unexpected do-compare" >&2; exit 1; }
	egrep "^HOST_GMPINC = .*/mpfr/src" Makefile > /dev/null ||
		{ echo "build.sh: MPFR of the tree not found" >&2; exit 1; }
	# stage 1 is built by GCC 4.7.4 itself, which can optimize it (the
	# default, -g, makes a slow compiler for stage 2); stages 2 and 3 get
	# the default BOOT_CFLAGS, -g -O2
	gmake STAGE1_CFLAGS="-g -O2"
	nekocheck $O
	gcc_compare
}

# stages 2 and 3 compared again; fixincludes built by the new compiler
gcc_compare() {
	# the comparison of gmake counts an object as different only when cmp
	# returns 1: compare the objects again, and see that there are some.
	# Stage 3, the current one, is in gcc/, libcpp/...; stage 2 in
	# prev-gcc/... (in stage2-gcc/... once another stage is current)
	test -f $O/compare || { echo "build.sh: stages not compared" >&2; exit 1; }
	cd $O
	if [ -d stage3-gcc ]; then s3=stage3-; else s3=; fi
	if [ -d stage2-gcc ]; then s2=stage2-; else s2=prev-; fi
	[ -d ${s2}gcc ] || { echo "build.sh: no objects of stage 2" >&2; exit 1; }
	find ${s2}* -name '*.o' -print | sed "s|^$s2||" > $W/compare.list
	n=0; bad=0
	rm -f $W/compared.list
	while read f; do
		test -f $s3$f || continue
		case $f in gcc/cc*-checksum.o) continue ;; esac
		n=`expr $n + 1`
		echo $f >> $W/compared.list
		if cmp -s $s2$f $s3$f 16 16; then :; else
			echo "build.sh: $f differs" >&2; bad=`expr $bad + 1`
		fi
	done < $W/compare.list
	echo "build.sh: stages 2 and 3: $n objects compared, $bad different"
	sed 's|/.*||' $W/compared.list | sort | uniq -c
	rm -f $W/compare.list $W/compared.list
	[ $bad -eq 0 ] && [ $n -gt 1000 ] || exit 1
	egrep "^ORIGINAL_(AS|LD)_FOR_TARGET=" $O/gcc/as $O/gcc/collect-ld
	# fixincl (run by mkheaders) calls the sed found at configure time,
	# GNU sed of brim_sed; the IRIX sed gives the same headers.
	# fixincludes is not bootstrapped: build it with the new compiler
	cd $O/fixincludes
	sed 's|^#define SED_PROGRAM .*|#define SED_PROGRAM "/usr/bin/sed"|' config.h > config.h.n
	mv config.h.n config.h
	rm -f *.o fixincl full-stamp
	gmake CC="$O/gcc/xgcc -B$O/gcc/"
}

install_gcc() {
	rm -rf $S
	mkdir -p $S
	cd $O
	gmake install DESTDIR=$S
	# the include directories of the new gcc: none of /usr/local or $B
	$S$P/bin/gcc -v -E -x c /dev/null 2>&1 |
		sed -n '/search starts here/,/End of search/p' > $W/incdirs
	cat $W/incdirs
	if egrep "/usr/local|$B/include" $W/incdirs; then
		echo "build.sh: unexpected include directory" >&2; exit 1
	fi
	rm -f $W/incdirs
	# -pthread: the errno of the thread in every file of the program
	printf '%s\n' '#ifdef _SGI_MP_SOURCE' 'sgi_mp_source_defined' '#endif' > $W/mp.c
	$S$P/bin/gcc -pthread -E $W/mp.c | egrep "^sgi_mp_source_defined" > /dev/null ||
		{ echo "build.sh: -pthread does not define _SGI_MP_SOURCE" >&2; exit 1; }
	rm -f $W/mp.c
}

depcheck() {	# CHECK=1: the GMP, MPFR and MPC test suites
	[ -n "$CHECK" ] || return 0
	# built by the new compiler: the one of their Makefile, prev-gcc
	# (stage 2), is gone
	for m in gmp mpfr mpc; do
		(cd $O/$m && gmake check CC="$O/gcc/xgcc -B$O/gcc/") \
			> $W/$m-check.log 2>&1 ||
			echo "build.sh: $m check failed, see $W/$m-check.log"
	done
}

binutils() {
	rm -rf $W/binutils-$BV $W/bu-objs
	unpack binutils-$BV.tar.bz2
	# readelf -p: "%6tx", which the IRIX printf does not know
	(cd $W/binutils-$BV && /usr/sbin/patch -p0 < $K/binutils-$BV-readelf-irix.patch)
	if find $W/binutils-$BV -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi
	mkdir $W/bu-objs
	cd $W/bu-objs
	# built by the new gcc, from the stage. ld and gold: the IRIX ld is
	# used (GNU ld is not usable on IRIX); GNU strip is removed after the
	# install (it damages IRIX objects). zlib: the one of IRIX (ifl_eoe,
	# ifl_dev), as for the binutils of Nekoware
	CC="$S$P/bin/gcc" CFLAGS="-g -O2" \
	bash ../binutils-$BV/configure --prefix=$P --disable-nls \
		--disable-ld --disable-gold --disable-werror --without-docdir
	gmake
	nekocheck $W/bu-objs
	if [ -n "$CHECK" ]; then
		gmake -k check > $W/binutils-check.log 2>&1 ||
			echo "build.sh: binutils check failed, see $W/binutils-check.log"
	fi
	gmake install DESTDIR=$S
	rm -f $S$P/bin/strip $S$P/mips-sgi-irix6.5/bin/strip \
		$S$P/share/man/man1/strip.1
	elfdump -L $S$P/bin/as | egrep "NEEDED|RPATH"
	elfdump -L $S$P/bin/as | egrep "NEEDED[ 	]*libz\.so\$" > /dev/null ||
		{ echo "build.sh: as is not linked with the libz of IRIX" >&2; exit 1; }
	if elfdump -L $S$P/bin/as | egrep RPATH; then
		echo "build.sh: as has an rpath" >&2; exit 1
	fi
}

finish() {
	cd $S$P
	# documentation is on the web; info pages need GNU info
	rm -rf share/info share/man/man7 share/locale
	find . -name '*.la' -print | xargs rm -f
	# libbfd and libopcodes are only for building binutils-based tools;
	# the gdb pretty-printers need a gdb with Python
	rm -f lib/libbfd.a lib/libopcodes.a include/ansidecl.h include/bfd.h \
		include/bfdlink.h include/dis-asm.h include/symcat.h \
		lib32/libstdc++.a-gdb.py lib64/libstdc++.a-gdb.py
	rm -rf share/gcc-$V
	# libiberty.a is a library of the build of GCC; nothing installed
	# needs it
	rm -f lib32/libiberty.a lib64/libiberty.a
	# man pages of binutils tools that are not built for IRIX
	(cd share/man/man1 && rm -f dlltool.1 nlmconv.1 windmc.1 windres.1)
	# the IRIX strip, with -s: the plain strip keeps the DWARF sections
	# (paths of the build). Never strip the archives.
	G=libexec/gcc/mips-sgi-irix6.5/$V
	for f in bin/* $G/cc1 $G/cc1plus $G/collect2 $G/lto-wrapper \
	    $G/install-tools/fixincl $G/plugin/gengtype; do
		/usr/bin/strip -s $f
	done
	# mkheaders (rebuilds include-fixed after an IRIX update) would run
	# fixinc.sh with the bash of the build; the IRIX sh gives the same
	# headers
	sed "s|$CONFIG_SHELL |/bin/sh |" $G/install-tools/mkheaders > $W/mkheaders
	cat $W/mkheaders > $G/install-tools/mkheaders
	rm -f $W/mkheaders
	if grep bash $G/install-tools/mkheaders; then
		echo "build.sh: mkheaders still runs bash" >&2; exit 1
	fi
	# hard links become symbolic links (inst would ship each copy)
	cd bin
	for f in mips-sgi-irix6.5-*; do
		t=`echo $f | sed 's/^mips-sgi-irix6\.5-//; s/^gcc-'$V'$/gcc/; s/^c++$/g++/'`
		rm -f $f; ln -s $t $f
	done
	rm -f c++; ln -s g++ c++
	cd ../mips-sgi-irix6.5/bin
	for f in *; do rm -f $f; ln -s ../../bin/$f $f; done
	mkdir -p $S$B/src/brim_gcc
	cp $D/dl/gcc-$V.tar.bz2 $D/dl/binutils-$BV.tar.bz2 $D/dl/$GMP.tar.bz2 \
		$D/dl/$MPFR.tar.bz2 $D/dl/$MPC.tar.gz $K/gcc-$V-libgomp-irix.patch \
		$K/gcc-$V-wctype-irix.patch $K/gcc-$V-mpfr-src.patch \
		$K/gcc-$V-pthread-irix.patch $K/gcc-$V-gmp-inttypes.patch \
		$K/binutils-$BV-readelf-irix.patch $S$B/src/brim_gcc/
	# no file of the stage may name Nekoware
	find $S -type f -print | $B/bin/perl -ne 'chomp; open F, "<", $_ or die;
		local $/; $c = <F>; print "$_\n" if $c =~ /nekoware/i' > $W/neko.list
	if [ -s $W/neko.list ]; then
		echo "build.sh: Nekoware named in:" >&2; cat $W/neko.list >&2; exit 1
	fi
	rm -f $W/neko.list
}

testsuite() {	# the GCC, libstdc++ and libgomp test suites (dejagnu of brimbelle)
	cd $O
	gmake -k check-gcc check-target-libstdc++-v3 check-target-libgomp \
		> $W/gcc-check.log 2>&1 || true
	echo "build.sh: see $W/gcc-check.log and the .sum files"
}

mkdir -p $W
case $STEP in
gcc) gcc_build ;;
compare) gcc_compare ;;
install) install_gcc ;;
depcheck) depcheck ;;
binutils) binutils ;;
finish) finish ;;
testsuite) testsuite ;;
all) gcc_build; install_gcc; depcheck; binutils; finish ;;
*) echo "usage: build.sh [gcc|compare|install|depcheck|binutils|finish|testsuite|all]" >&2; exit 1 ;;
esac
