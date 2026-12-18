#!/bin/sh
# build.sh: build mandoc 1.14.6 for brim_mandoc with MIPSpro c99 and
# brim_gmake, and install it in stage/brim_mandoc.
# CHECK=1 also runs the regression suite of mandoc (regress/regress.pl,
# with brim_perl; results in build/mandoc/regress.log).
set -e
V=1.14.6
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) write their
# temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_mandoc
S=$D/stage/brim_mandoc
B=/usr/brimbelle
W=$D/build/mandoc
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/mandoc-$V.tar.gz | tar xf -
# the Makefile wants a BSD install (several files, then a directory):
# IRIX has none; the install-sh of the OpenSSH source does it
gzip -dc $D/dl/openssh-10.6p2.tar.gz | tar xf - openssh-10.6p2/install-sh
mv openssh-10.6p2/install-sh $W/install-sh
rmdir openssh-10.6p2
chmod 755 $W/install-sh
cd mandoc-$V
# git apply outside the repository: GIT_CEILING_DIRECTORIES keeps git
# from taking the build tree for a part of ~/brimbelle
GIT_CEILING_DIRECTORIES=$D/build git apply -p1 $K/mandoc-$V-irix.patch

# configure.local: what configure does not find by itself.
# MANPATH_DEFAULT, MANPATH_BASE: the man of mandoc (masked by the IRIX
#   man, see the release notes) looks in /usr/brimbelle/share/man; it
#   cannot read the packed (pack(1), .z) pages of /usr/share/catman.
# OSNAME: the footer of mdoc pages without .Os; configure would put
#   "IRIX64 6.5" (uname of the build system).
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   program.
# -I, -L, -rpath /usr/brimbelle/lib32: libz of brim_zlib, not the one of
#   IRIX (ifl_eoe).
# LN="ln -sf": man, apropos, whatis and makewhatis are symbolic links to
#   mandoc (inst would copy hard links).
cat > configure.local <<EOF
PREFIX=$B
BINDIR=$B/bin
SBINDIR=$B/sbin
MANDIR=$B/share/man
MANPATH_DEFAULT=$B/share/man
MANPATH_BASE=$B/share/man
OSNAME="IRIX 6.5"
CC="c99 -n32"
CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196 -I$B/include"
LDFLAGS="-L$B/lib32 -rpath $B/lib32"
LN="ln -sf"
INSTALL="$W/install-sh -c"
EOF
sh ./configure > $W/configure.log 2>&1 || { cat $W/configure.log >&2; exit 1; }
cat $W/configure.log
# the IRIX vsnprintf is not C99: the patch fixes the vasprintf of mandoc,
# which must be the one used
if egrep '^#define HAVE_VASPRINTF 0' config.h > /dev/null; then :; else
	echo "build.sh: vasprintf of IRIX used?" >&2; exit 1
fi
if egrep '^CC.*= *c99 -n32' Makefile.local > /dev/null; then :; else
	echo "build.sh: CC is not c99" >&2; exit 1
fi
# configure writes /etc/man.conf, with no option to change it; brimbelle
# keeps its configuration files in /usr/brimbelle/etc (the patch changes
# the pages to match)
sed 's|^#define MAN_CONF_FILE "/etc/man.conf"$|#define MAN_CONF_FILE "/usr/brimbelle/etc/man.conf"|' \
	config.h > config.h.new
mv config.h.new config.h
if egrep '^#define MAN_CONF_FILE "/usr/brimbelle/etc/man.conf"$' config.h \
	> /dev/null; then :; else
	echo "build.sh: MAN_CONF_FILE not changed" >&2; exit 1
fi
gmake

if [ -n "$CHECK" ]; then
	if (cd regress && perl regress.pl > $W/regress.log 2>&1); then
		r=PASS
	else
		r=FAIL
	fi
	echo "$r: regress.pl" | tee -a $W/regress.log
fi

rm -rf $S
gmake base-install DESTDIR=$S
cd $S$B
# the IRIX man stays the man (decided 2026-12-18, 1.14.6-2): it finds the
# IRIX pages and the brimbelle ones, and formats these with mandoc
# (MANFMTCMD, libexec/mandoc-manfmt); the man, apropos, whatis and
# makewhatis of mandoc cannot read the packed IRIX pages and would come
# before the IRIX ones in a PATH that has /usr/brimbelle/bin first
rm bin/man bin/apropos bin/whatis sbin/makewhatis
rmdir sbin
rm share/man/man1/man.1 share/man/man1/apropos.1 share/man/man1/whatis.1
rm share/man/man5/mandoc.db.5 share/man/man8/makewhatis.8
rmdir share/man/man8
# the Makefile installs 0555 programs and 0444 pages; the IRIX strip
# cannot open a read-only file, and brimbelle files are 0755 and 0644
chmod 755 bin/mandoc bin/demandoc bin/soelim
find share/man -type f -exec chmod 644 {} \;
/usr/bin/strip bin/mandoc bin/demandoc bin/soelim
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
elfdump -Dl bin/mandoc | egrep 'lib'
# libz.so.1 is brim_zlib; the libz of IRIX is libz.so
if elfdump -Dl bin/mandoc | egrep 'libz\.so\.1' > /dev/null; then :; else
	echo "build.sh: mandoc is not linked with libz.so.1 of brim_zlib" >&2
	exit 1
fi
# the formatter of the IRIX man (MANFMTCMD), see mandoc-manfmt.sh
mkdir -p libexec
cp $K/mandoc-manfmt.sh libexec/mandoc-manfmt
chmod 755 libexec/mandoc-manfmt
ls -l bin libexec

# the installed mandoc on every man page of the system that built it
# (/usr/brimbelle/share/man): no crash, no output missing
(
cd $B/share/man
n=0; bad=0; c0=0; c12=0; c3=0
for f in `find man1 man3 man5 man7 man8 mann -type f -print`; do
	n=`expr $n + 1`
	if $S$B/bin/mandoc -Tascii $f > $W/page.out 2> $W/page.err; then
		r=0
	else
		r=$?
	fi
	# 0 ok, 1 notes, 2 warnings, 3 errors: the page is still formatted;
	# 4 and more: unsupported, bad argument, system error or signal
	if [ $r -ge 4 ] || [ ! -s $W/page.out ]; then
		echo "build.sh: mandoc $f: status $r" >&2; bad=1
	fi
	case $r in
	0) c0=`expr $c0 + 1` ;;
	1|2) c12=`expr $c12 + 1` ;;
	3) c3=`expr $c3 + 1` ;;
	esac
done
echo "mandoc: $n pages of $B/share/man formatted (status 0: $c0, 1-2: $c12, 3: $c3)"
[ $bad = 0 ] || exit 1
)
# the IRIX man with MANFMTCMD set to mandoc-manfmt (a copy that runs the
# staged mandoc), from another directory: pages that include others
# (.so man1/bzip2.1, relative to the root of the man pages)
(
sed "s|/usr/brimbelle/bin/mandoc|$S$B/bin/mandoc|" libexec/mandoc-manfmt \
	> $W/manfmt
chmod 755 $W/manfmt
MANFMTCMD=$W/manfmt; PAGER=cat; MANPAGER=cat
export MANFMTCMD PAGER MANPAGER
cd $W
man -M $B/share/man bunzip2 > $W/bunzip2.out 2>&1
if col -b < $W/bunzip2.out | egrep 'bzip2, bunzip2' > /dev/null; then
	echo "man: bunzip2 (.so man1/bzip2.1) formatted by mandoc"
else
	echo "build.sh: man bunzip2:" >&2; head -20 $W/bunzip2.out >&2; exit 1
fi
# zshall: 15 pages included
man -M $B/share/man zshall > $W/zshall.out 2>&1
if col -b < $W/zshall.out | egrep 'PRECOMMAND MODIFIERS' > /dev/null; then
	echo "man: zshall (15 .so) formatted by mandoc, `wc -l < $W/zshall.out` lines"
else
	echo "build.sh: man zshall:" >&2; head -20 $W/zshall.out >&2; exit 1
fi
)
mkdir -p src/brim_mandoc
cp $D/dl/mandoc-$V.tar.gz $K/mandoc-$V-irix.patch src/brim_mandoc/
