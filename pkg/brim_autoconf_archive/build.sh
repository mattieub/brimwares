#!/bin/sh
# build.sh: install the GNU Autoconf Archive 2026.12.26 (about 570 m4
# macros, AX_*, for configure.ac files: AX_CXX_COMPILE_STDCXX,
# AX_CHECK_COMPILE_FLAG, AX_BOOST_BASE...) for brim_autoconf_archive,
# in share/aclocal, where aclocal (brim_automake) finds them, and in
# stage/brim_autoconf_archive. Nothing is compiled.
set -e
V=2026.12.26
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_autoconf_archive
S=$D/stage/brim_autoconf_archive
B=/usr/brimbelle
W=$D/build/autoconf-archive
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/autoconf-archive-$V.tar.xz | tar xf -
cd autoconf-archive-$V
bash ./configure --prefix=$B > $W/configure.log 2>&1 || { tail -20 $W/configure.log >&2; exit 1; }
gmake > $W/make.log 2>&1 || { tail -20 $W/make.log >&2; exit 1; }
rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
cd $S$B
rm -rf share/info share/doc
n=`ls share/aclocal/*.m4 | wc -l | tr -d ' '`
echo "share/aclocal: $n macro files"
# the macros of AbiWord 3.0.8 (brim_abiword), among others
for m in ax_cxx_compile_stdcxx ax_cxx_compile_stdcxx_11 ax_check_compile_flag \
    ax_append_compile_flags ax_append_flag ax_require_defined ax_boost_base; do
	[ -f share/aclocal/$m.m4 ] || { echo "build.sh: $m.m4 missing" >&2; exit 1; }
done
# each file defines the macro of its name (AC_DEFUN([AX_NAME]...): the
# files that do not are listed (some define a family of macros under
# other names: AX_caolan_CHECK_PACKAGE, ACX_CHECK_DOS_FILESYS...)
for f in share/aclocal/*.m4; do
	m=`basename $f .m4 | tr '[a-z]' '[A-Z]'`
	if egrep "(AC_DEFUN(_ONCE)?|m4_defun)\\(\\[$m\\]" $f > /dev/null; then :; else
		echo "  $f"
	fi
done > $W/names.list
echo "`wc -l < $W/names.list | tr -d ' '` files define other names than theirs:"
cat $W/names.list
mkdir -p src/brim_autoconf_archive
cp $D/dl/autoconf-archive-$V.tar.xz src/brim_autoconf_archive/
cd $S
find . -type f -print | egrep -v '/aclocal/' | sort
