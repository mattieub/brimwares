#!/bin/sh
# build.sh: build Python 3.15.3 for brim_python3 with gcc of brim_gcc
# 4.7.4, n32, MIPS IV, scheduled for the R12000, over the libraries of
# brimbelle, and install it in stage/brim_python3.
# gcc, not MIPSpro: CPython needs C11 (-std=gnu11) and the __atomic
# builtins of gcc (4.7 has them; it has no stdatomic.h).
# CHECK=1 also runs the test suite (build/python3/test.log).
set -e
V=3.15.3
VV=3.15
D=${BRIM:-$HOME/brimbelle}
# the compilers (gcc: /var/tmp/cc*) and the tests write their temporary
# files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_python3
S=$D/stage/brim_python3
B=/usr/brimbelle
W=$D/build/python3
PATH=$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
CONFIG_SHELL=$B/bin/bash
PKG_CONFIG_PATH=$B/lib32/pkgconfig
export PATH CONFIG_SHELL PKG_CONFIG_PATH

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/Python-$V.tar.xz | tar xf -
cd Python-$V
# the patch for IRIX and gcc 4.7: see the relnotes
GIT_CEILING_DIRECTORIES=$W git apply -p1 $K/python-$V-irix.patch

# OPT: -O2 (CPython uses -O3 by default; gcc 4.7 is old), no -g.
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library and threaded program.
# -D_SGI_SOURCE: the interfaces of IRIX beside POSIX (gcc defines it,
#   but not with the -std=c11 of the core); see the patch of configure.
# ax_cv_c_float_words_bigendian: configure cannot read it from an object
#   of IRIX; MIPS is big-endian.
# ac_cv_buggy_getaddrinfo: the test fails only because getnameinfo() of
#   IRIX does not give the numeric form of "::" (EAI_NONAME); the rest is
#   right, and the other choice is --disable-ipv6.
# ac_cv_header_sys_devpoll_h: no select.devpoll, as for brim_libevent: the
#   /dev/poll of IRIX never reports a pipe or a pty ready, and asyncio
#   would choose it.
# ac_cv_posix_semaphores_enabled: the test makes "/autoconf", which on
#   IRIX is a file in the root directory (EACCES); the patch puts the
#   semaphores of multiprocessing in $TMPDIR.
# ac_cv_enable_visibility: no -fvisibility=hidden, which gcc ignores on
#   IRIX (no symbol visibility there).
# --libdir: libpython3.15.so in lib32; the standard library stays in
#   lib/python3.15 (platlibdir lib), as the script library of Tcl.
# --without-static-libpython: no libpython3.15.a beside the .so.
# --without-system-libmpdec: _decimal with the libmpdec of CPython.
# --with-system-expat: pyexpat over brim_expat.
# LDSHARED: configure knows IRIX no more and would take a bare ld.  The
#   patch gives IRIX the shared libpython of Linux and links the modules
#   with it (LIBPYTHON), so that ld32 reports what IRIX lacks.
CC=$B/gcc-4.7/bin/gcc LDSHARED='$(CC) -shared' \
OPT="-DNDEBUG -fwrapv -O2 -Wall" \
CFLAGS="-mabi=n32 -mips4 -mtune=r12000 -D_SGI_MP_SOURCE" \
CPPFLAGS="-D_SGI_SOURCE -I$B/include" \
LDFLAGS="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
ax_cv_c_float_words_bigendian=yes ac_cv_enable_visibility=no \
ac_cv_buggy_getaddrinfo=no \
ac_cv_header_sys_devpoll_h=no ac_cv_posix_semaphores_enabled=yes \
bash ./configure --prefix=$B --libdir=$B/lib32 --mandir=$B/share/man \
	--enable-shared --without-static-libpython --without-system-libmpdec \
	--with-system-expat \
	--with-ensurepip=install \
	> $W/configure.log 2>&1 || { tail -30 $W/configure.log >&2; exit 1; }
# the modules that configure could not build
egrep '^MODULE_[A-Z0-9_]*_STATE=' Makefile | egrep -v '=(yes|n/a)$' || true
# -k: every error of the build at once
gmake -k > $W/make.log 2>&1 || {
	egrep -n "error:|Error [0-9]" $W/make.log | tail -40 >&2; exit 1; }
# ld32 lists unresolved symbols of a DSO but makes it
if egrep Unresolved $W/make.log >&2; then
	echo "build.sh: unresolved symbols" >&2; exit 1
fi
egrep -i 'failed to build|following modules|_ctypes|not found' $W/make.log | head -20 || true
x=`LD_LIBRARYN32_PATH=. ./python -c 'import sys, ssl, sqlite3, ctypes, _tkinter, readline, decimal, lzma, bz2, zlib, curses; print(sys.version.split()[0], sqlite3.sqlite_version, ssl.OPENSSL_VERSION)'`
echo "check: $x"

if [ -n "$CHECK" ]; then
	# -j1: each test file in a worker process, so that a crash or a
	# timeout ends that file only (without -j, --timeout ends the run).
	# An absolute LD_LIBRARYN32_PATH: the test files run in temporary
	# directories, and so do the pythons they start.
	LD_LIBRARYN32_PATH=`pwd` ./python -m test -j1 -u all,-network,-urlfetch,-gui \
		--timeout 1800 > $W/test.log 2>&1 < /dev/null || true
	tail -40 $W/test.log
fi

# SOURCE_DATE_EPOCH: compileall and pip (ensurepip) then make the .pyc
# with --invalidation-mode checked-hash, a hash of the .py instead of its
# time: inst gives the installed .py files the time of the installation,
# which made the timestamp .pyc of 3.15.3-1 stale, and Python compiled the
# modules of the standard library again at every start (3.15.3-2)
SOURCE_DATE_EPOCH=`perl -e 'print time'`
export SOURCE_DATE_EPOCH
rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || {
	tail -30 $W/install.log >&2; exit 1; }
# no timestamp .pyc left (the flags of their header are 0; checked-hash: 3)
n=`find $S$B/lib/python$VV -name '*.pyc' -print | perl -ne 'chomp; open F, $_ or die; read F, $h, 8; $n++ if unpack("V", substr($h, 4, 4)) != 3; END { print $n + 0 }'`
if [ "$n" != 0 ]; then echo "build.sh: $n .pyc not checked-hash" >&2; exit 1; fi
cd $S$B
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
mkdir -p src/brim_python3
cp $D/dl/Python-$V.tar.xz $K/python-$V-irix.patch src/brim_python3/
ls bin lib32
du -sk lib/python$VV
