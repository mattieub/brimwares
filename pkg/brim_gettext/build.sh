#!/bin/sh
# build.sh: build GNU gettext 1.0 for brim_gettext and install it in
# stage/brim_gettext. gcc of brim_gcc 4.7.4, n32, MIPS IV, scheduled for
# the R12000, shared and static libraries.
#
# Not MIPSpro: xgettext includes tree-sitter parsers (Rust, Go, D,
# TypeScript, OCaml), generated C whose tables (ts_field_map_slices,
# ts_alias_sequences) give designated initializers after a gap in the
# indices, in arrays of structures and of arrays: MIPSpro 7.4.4m puts
# them at the wrong index (tools/mipspro/README, bug 1), without any
# diagnostic. brim_gcc is configured --disable-shared, so libgcc is
# linked in statically.
# CHECK=1 also runs the tests of gettext-runtime, libtextstyle and
# gettext-tools (logs in build/gettext/check-*.log); not the gnulib tests
# (the replacement functions), as in brim_m4.
set -e
V=1.0
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_gettext
S=$D/stage/brim_gettext
B=/usr/brimbelle
W=$D/build/gettext
# GNU sed (brim_sed) first: libtool truncates its commands with the IRIX sed
PATH=$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/gettext-$V.tar.xz | tar xf -
cd gettext-$V
# The IRIX patch, in each copy of gnulib:
# - getprogname.c: the /proc/pinfo code that gnulib had before it dropped
#   IRIX (as in brim_m4; "#error not ported" otherwise);
# - wchar.in.h: the IRIX <wchar.h> includes <wctype.h> before it defines
#   mbstate_t; the nested <wchar.h> only includes the system one.
# - sys_select.in.h (gettext-tools): <sys/types.h> includes
#   <sys/bsd_types.h>, which includes <sys/select.h>, also from
#   <sys/timespec.h> before timespec_t, which the <signal.h> of the gnulib
#   <sys/select.h> needs: the nested one only includes the system one
#   (gnulib does so for Solaris).
# - wctype.in.h: wctype("blank") fails on IRIX, so gnulib replaces
#   wctype_t, also where it does not replace wctype nor iswctype; the
#   IRIX <wchar.h> declares iswctype again after <wctype.h>, then with
#   the other type (libgettextpo did not build). wctype_t is replaced
#   only with them.
patch -p1 -s < $K/gettext-$V-irix.patch
if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi
find . -name '*.orig' -print | xargs rm -f

# _SGI_MP_SOURCE: errno is the errno of the thread, (*__oserror()), in
#   every file; tools/errnocheck.sh checks the stage below.
# --enable-threads=posix: libintl locks its tables for the threaded
#   programs (glib).
# --disable-c++: no libasprintf (C++, it would need the libstdc++ of
#   gcc); the C++ parts of the tools are tests only.
# --disable-java, --disable-csharp, --disable-d, --disable-modula2: no
#   such compiler on IRIX.
# --disable-openmp: msgmerge single-threaded, no libgomp.
# --disable-acl, --disable-xattr: gnulib no longer knows the ACLs and
#   attributes of IRIX.
# --without-git, --without-cvs: the autopoint archive is a tar file
#   compressed by xz (brim_xz), not a git repository.
# --without-emacs: no Emacs, no PO mode.
# libxml2, libunistring: not on IRIX, the subsets included in gettext.
# json-c: not on IRIX; spit (machine translation) is then a python3
#   script.
# -Wl,-rpath: the test programs of configure must find libiconv.so.3 in
#   /usr/brimbelle/lib32 when they run; without it "checking for working
#   iconv" failed, and gettext was built without iconv (msgfmt could not
#   convert any catalog).
CC=$B/gcc-4.7/bin/gcc \
CFLAGS="-mabi=n32 -mips4 -mtune=r12000 -O2 -D_SGI_MP_SOURCE -Werror=implicit-function-declaration" \
LDFLAGS="-L$B/lib32 -Wl,-rpath,$B/lib32" \
	$B/bin/bash ./configure --prefix=$B --libdir=$B/lib32 \
	--disable-dependency-tracking --enable-shared --enable-static \
	--enable-threads=posix --disable-c++ --disable-java --disable-csharp \
	--disable-d --disable-modula2 --disable-openmp --disable-acl \
	--disable-xattr --without-git --without-cvs --without-emacs \
	--with-libiconv-prefix=$B --with-libncurses-prefix=$B
# GNU libiconv in every part (libintl converts the catalogs to the charset
# of the locale)
for c in gettext-runtime libtextstyle gettext-tools; do
	grep "^#define HAVE_ICONV 1" $c/config.h > /dev/null || { echo "build.sh: $c without iconv" >&2; exit 1; }
done
# gettext-tools/gnulib-tests: the tests of the gnulib replacement
# functions are not run (as in brim_m4), and their library does not build
# on IRIX (endian.h: the IRIX <sys/endian.h> wants <standards.h> first).
# Left out of SUBDIRS here: on the command line, SUBDIRS would go to
# every sub-make.
sed '/^SUBDIRS = /s/ gnulib-tests / /' gettext-tools/Makefile > gettext-tools/Makefile.new
mv gettext-tools/Makefile.new gettext-tools/Makefile
gmake

if [ -n "$CHECK" ]; then
	for t in gettext-runtime/tests libtextstyle/tests gettext-tools/tests; do
		l=$W/check-`echo $t | sed 's|/.*||'`.log
		if (cd $t && gmake check) > $l 2>&1; then r=PASS; else r=FAIL; fi
		echo "$r: $t" | tee -a $W/check.log
	done
fi

rm -rf $S
gmake install DESTDIR=$S
cd $S$B
# libtool cannot relink programs against libraries in DESTDIR on IRIX
# (inherit_rpath): it installed its wrapper scripts. Each wrapper holds
# the relink command, with /usr/brimbelle/lib32 as the only run path; run
# it against the staged libraries (as brim_curl and brim_libjpeg do).
for f in bin/* libexec/gettext/*; do
	grep "temporary wrapper script for" $f > /dev/null || continue
	relink_command=
	eval "`sed -n '/^relink_command=/p' $f`"
	if [ -z "$relink_command" ]; then echo "build.sh: $f: no relink command" >&2; exit 1; fi
	relink_command=`echo "$relink_command" | sed "s|@OUTPUT@|$S$B/$f.new|; s| -L$B/lib32 | -L$S$B/lib32 -L$B/lib32 |"`
	eval "$relink_command"
	mv $f.new $f
	chmod 755 $f
	/usr/bin/strip $f
	echo "build.sh: $f linked again"
done
rmdir lib32/gettext
rm -f lib32/*.la
rm -rf share/doc share/info
# libtool installs them 0644; IRIX shared objects are usually 0755
chmod 755 lib32/lib*.so.*
# no object of the stage may use the global errno
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
mkdir -p src/brim_gettext
cp $D/dl/gettext-$V.tar.xz $K/gettext-$V-irix.patch src/brim_gettext/
