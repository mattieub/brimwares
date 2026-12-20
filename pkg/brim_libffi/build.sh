#!/bin/sh
# build.sh: build libffi 3.8.3 for brim_libffi with gcc of brim_gcc 4.7.4,
# n32, MIPS IV, scheduled for the R12000, and install it in
# stage/brim_libffi. gcc, not MIPSpro: src/mips/n32.S is written for the
# GNU assembler (brim_gcc uses it). brim_gcc is configured
# --disable-shared, so libgcc is linked statically.
# The test suite (DejaGnu, brim_dejagnu) runs: build/libffi/check.log.
set -e
V=3.8.3
D=${BRIM:-$HOME/brimbelle}
# the compilers (gcc: /var/tmp/cc*) and the tests write their temporary
# files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libffi
S=$D/stage/brim_libffi
B=/usr/brimbelle
W=$D/build/libffi
PATH=$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/libffi-$V.tar.gz | tar xf -
cd libffi-$V
# include/ffi.h.in: #pragma pack 8 for MIPSpro only (gcc warns of it)
GIT_CEILING_DIRECTORIES=$D/build git apply -p1 $K/libffi-$V-irix.patch

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (python3 loads it with libpthread).
# --disable-multi-os-directory: the library in lib32, not in the
#   directory that gcc -print-multi-os-directory gives.
# --disable-symvers: ld32 has no version scripts (and ignores the
#   options it does not know, so the configure test would pass).
CC=$B/gcc-4.7/bin/gcc \
CFLAGS="-mabi=n32 -mips4 -mtune=r12000 -O2 -D_SGI_MP_SOURCE -Werror=implicit-function-declaration" \
LDFLAGS="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --mandir=$B/share/man \
	--infodir=$B/share/info --disable-multi-os-directory \
	--disable-symvers \
	> $W/configure.log 2>&1 || { tail -30 $W/configure.log >&2; exit 1; }
egrep -i 'host system|symbol versioning|static tramp|exec|cfi|long double' $W/configure.log || true
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
elfdump -L .libs/libffi.so.[0-9]* | egrep 'SONAME|NEEDED|RPATH' || true

# the test suite: DejaGnu (runtest of brim_dejagnu, expect of brim_expect)
# the test suite gives gcc -fno-diagnostics-color (testsuite/lib/libffi.exp),
# which gcc 4.7 does not know (4.9): every test failed to compile
sed -e 's/ -fno-diagnostics-color//' testsuite/lib/libffi.exp > $W/libffi.exp
cat $W/libffi.exp > testsuite/lib/libffi.exp
if grep -e '-fno-diagnostics-color' testsuite/lib/libffi.exp; then
	echo "build.sh: libffi.exp still has -fno-diagnostics-color" >&2; exit 1
fi
gmake check > $W/check.log 2>&1 || true
egrep '^# of |^=== .* Summary' $W/check.log || true
# DejaGnu counts every line the compiler prints as a failure ("test for
# excess errors"): gcc 4.7 warns of a -Wno- option and of a macro of the
# tests, ld32 of an unused libm. The verdict is the execution of the
# tests. Known failures, bugs of the tests in n32 (long and pointers of 4
# bytes, ffi_arg of 8): libffi.call/plan.c gets a pointer result in a
# void * (libffi writes an ffi_arg there, as documented: a bus error),
# libffi.closures/cls_ulong_va.c writes an unsigned long result into the
# ffi_arg of the closure (big-endian: in its high half);
# libffi.threads/tsan.c needs -fsanitize=thread.
perl -e '
	while (<>) {
		$p++ if /^PASS: .* execution test/;
		next unless /^(FAIL|UNRESOLVED): /;
		next if /^FAIL: .* \(test for excess errors\)/;
		next if /^FAIL: libffi\.(call\/plan|closures\/cls_ulong_va)\.c .* execution test/;
		next if /^UNRESOLVED: libffi\.threads\/tsan\.c /;
		print; $bad++;
	}
	print "execution tests passed: $p\n";
	exit($bad ? 1 : 0);
' */testsuite/libffi.log > $W/verdict.log || {
	cat $W/verdict.log >&2; echo "build.sh: the test suite fails" >&2; exit 1; }
cat $W/verdict.log

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || {
	tail -30 $W/install.log >&2; exit 1; }
cd $S$B
rm -f lib32/libffi.la share/info/dir
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
mkdir -p src/brim_libffi
cp $D/dl/libffi-$V.tar.gz src/brim_libffi/
cp $K/libffi-$V-irix.patch src/brim_libffi/
find . \( -type f -o -type l \) -print | sort
