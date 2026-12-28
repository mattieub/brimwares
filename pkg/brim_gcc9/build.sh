#!/bin/sh
# build.sh: build GCC 9.5.0 (C, C++) for brim_gcc9, prefix
# /usr/brimbelle/gcc-9, beside GCC 4.7.4 (brim_gcc), and install it in
# stage/brim_gcc9.
#
# GCC is bootstrapped in 3 stages from the installed brim_gcc (4.7.4):
# stage 1 is built by it, stage 2 by stage 1, stage 3 by stage 2, and the
# objects of stages 2 and 3 must be identical. GMP, MPFR and MPC are in
# the GCC tree: built at each stage and compared too, static, linked into
# cc1/cc1plus; nothing of them is shipped. The assembler is GNU as
# 2.23.1 of brim_gcc, the linker the IRIX ld (ld32). No Nekoware at
# build time. The result needs no Nekoware: libgcc, libstdc++ and
# libgomp are static (--disable-shared).
# Both multilibs are built: n32 (default, lib32) and 64 (-mabi=64, lib64).
#
# Steps can be run alone, in this order: build.sh gcc|install|finish
# (default all); resume takes gcc up again where it stopped, in the same
# tree. gcc ends with compare (stages 2 and 3 compared again,
# fixincludes rebuilt), which can also be run alone on a built tree.
# build.sh testsuite runs the GCC, libstdc++ and libgomp test suites
# (days); all does not run it.
set -e
V=9.5.0
GMP=gmp-5.1.3
MPFR=mpfr-3.1.6
MPC=mpc-1.0.3
D=${BRIM:-$HOME/brimbelle}
# the compilers and the tests write their temporary files in TMPDIR:
# keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_gcc9
S=$D/stage/brim_gcc9
B=/usr/brimbelle
P=$B/gcc-9
P47=$B/gcc-4.7
W=$D/build/gcc9-build
O=$W/gcc-objs
# the gcc of the installed brim_gcc builds stage 1
PATH=$P47/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash; export CONFIG_SHELL
CC=gcc; CXX=g++; export CC CXX
unset LD_LIBRARY_PATH LD_LIBRARYN32_PATH LD_LIBRARY64_PATH CPATH \
	C_INCLUDE_PATH CPLUS_INCLUDE_PATH LIBRARY_PATH GCC_EXEC_PREFIX \
	COMPILER_PATH
STEP=${1:-all}

unpack() {	# unpack ARCHIVE into $W
	case $1 in
	*.xz) xz -dc $D/dl/$1 | gtar xf - -C $W ;;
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
	unpack gcc-$V.tar.xz
	# GMP, MPFR and MPC in the tree: bootstrapped with GCC
	unpack $GMP.tar.bz2; mv $W/$GMP $W/gcc-$V/gmp
	unpack $MPFR.tar.bz2; mv $W/$MPFR $W/gcc-$V/mpfr
	unpack $MPC.tar.gz; mv $W/$MPC $W/gcc-$V/mpc
	cd $W/gcc-$V
	# the IRIX target (SGUG RSE, rebased; -pthread with _SGI_MP_SOURCE)
	/usr/sbin/patch -p1 < $K/gcc-$V-irix.patch > $W/patch.log 2>&1 ||
		{ cat $W/patch.log >&2; exit 1; }
	# IRIX names it _SC_NPROC_ONLN: libgomp would always use one thread
	/usr/sbin/patch -p0 < $K/gcc-$V-libgomp-irix.patch >> $W/patch.log 2>&1 ||
		{ cat $W/patch.log >&2; exit 1; }
	# std::ctype<wchar_t>::is() and the IRIX classes of several bits
	/usr/sbin/patch -p0 < $K/gcc-$V-wctype-irix.patch >> $W/patch.log 2>&1 ||
		{ cat $W/patch.log >&2; exit 1; }
	# genautomata: the reservations of 7 MIPS models limited to 10 cycles
	# (GCC PR 77510), or it needs about 2.4 GB of memory
	/usr/sbin/patch -p1 < $K/gcc-$V-mips-automaton.patch >> $W/patch.log 2>&1 ||
		{ cat $W/patch.log >&2; exit 1; }
	# GMP: <stdint.h> too, for uint_least32_t (the IRIX <inttypes.h> has
	# no int_least types outside the c99 mode of MIPSpro)
	/usr/sbin/patch -p0 < $K/gcc-$V-gmp-inttypes.patch >> $W/patch.log 2>&1 ||
		{ cat $W/patch.log >&2; exit 1; }
	# libstdc++: operator new and PTRDIFF_MAX, memalign and small alignments,
	# the C99 vsnprintf of IRIX for the numbers of the streams, in_avail()
	# on files (FIONREAD gives 0)
	/usr/sbin/patch -p1 < $K/gcc-$V-libstdc++-irix.patch >> $W/patch.log 2>&1 ||
		{ cat $W/patch.log >&2; exit 1; }
	if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi
	egrep -i "offset|fuzz" $W/patch.log || true
	mkdir $O
	cd $O
	# --with-build-config=no: bootstrap-debug, the default, compares the
	# objects after strip, and the IRIX strip leaves ET_REL objects as
	# they are; stages 2 and 3 are both built with -g and compared whole
	# (cmp of IRIX, from byte 16). --with-local-prefix=$P: the include
	# directory of gcc itself, already searched; neither /usr/local/include
	# nor $B/include (zlib.h and iconv.h of brimbelle would hide those of
	# IRIX, without their libraries): a program gives its -I, -L and
	# -rpath. --with-as: GNU as 2.23.1 of brim_gcc (prerequisite).
	# --disable-tls: IRIX (rld) has no thread-local storage; GCC emulates
	# it (as SGUG: --enable-tls=no). --disable-plugin: plugins need shared
	# libraries and the -rdynamic of GNU ld. libsanitizer, libitm, libvtv:
	# not ported to IRIX. --with-tune: the code is scheduled for the
	# R10000/R12000 unless -mtune is given; still MIPS IV.
	bash ../gcc-$V/configure --prefix=$P --with-local-prefix=$P \
		--with-gnu-as --with-as=$P47/bin/as --without-gnu-ld --with-ld=/usr/bin/ld \
		--enable-bootstrap --with-build-config=no \
		--disable-libssp --disable-nls --disable-lto --disable-plugin \
		--disable-libsanitizer --disable-libitm --disable-libvtv --disable-tls \
		--disable-shared --enable-static --enable-threads=posix \
		--enable-libgomp --enable-obsolete --enable-checking=release \
		--enable-languages=c,c++ --with-arch=mips4 --with-tune=r12000 \
		--with-abi=n32 > $W/configure.log 2>&1 ||
		{ tail -20 $W/configure.log >&2; exit 1; }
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
	gmake STAGE1_CFLAGS="-g -O2" STAGE1_CXXFLAGS="-g -O2"
	nekocheck $O
	gcc_compare
}

# the bootstrap of gcc_build taken up again where it stopped, in the same
# tree (after a fix of the tree)
gcc_resume() {
	cd $O
	gmake STAGE1_CFLAGS="-g -O2" STAGE1_CXXFLAGS="-g -O2"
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
	gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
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
	# the assembler and the linker that the driver runs
	$S$P/bin/gcc -print-prog-name=as
	$S$P/bin/gcc -print-prog-name=ld
}

finish() {
	cd $S$P
	# documentation is on the web; info pages need GNU info
	rm -rf share/info share/man/man7 share/locale
	find . -name '*.la' -print | xargs rm -f
	# the gdb pretty-printers need a gdb with Python
	rm -f lib32/libstdc++.a-gdb.py lib64/libstdc++.a-gdb.py
	rm -rf share/gcc-$V
	# libiberty.a is a library of the build of GCC; nothing installed
	# needs it
	rm -f lib32/libiberty.a lib64/libiberty.a lib/libiberty.a
	# the IRIX strip, with -s: the plain strip keeps the DWARF sections
	# (paths of the build). Never strip the archives.
	G=libexec/gcc/mips-sgi-irix6.5/$V
	for f in bin/* $G/cc1 $G/cc1plus $G/collect2 $G/lto-wrapper \
	    $G/install-tools/fixincl; do
		if [ -f $f ] && [ ! -h $f ]; then /usr/bin/strip -s $f; fi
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
	mkdir -p $S$B/src/brim_gcc9
	cp $D/dl/gcc-$V.tar.xz $D/dl/$GMP.tar.bz2 $D/dl/$MPFR.tar.bz2 \
		$D/dl/$MPC.tar.gz $K/gcc-$V-irix.patch $K/gcc-$V-libgomp-irix.patch \
		$K/gcc-$V-wctype-irix.patch $K/gcc-$V-gmp-inttypes.patch \
		$K/gcc-$V-mips-automaton.patch $K/gcc-$V-libstdc++-irix.patch \
		$S$B/src/brim_gcc9/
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
resume) gcc_resume ;;
compare) gcc_compare ;;
install) install_gcc ;;
finish) finish ;;
testsuite) testsuite ;;
all) gcc_build; install_gcc; finish ;;
*) echo "usage: build.sh [gcc|resume|compare|install|finish|testsuite|all]" >&2; exit 1 ;;
esac
