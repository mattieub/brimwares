#!/bin/sh
# build.sh: build Irssi 1.4.5 (text-mode IRC client, with Perl scripts)
# for brim_irssi with MIPSpro, brim_bash and brim_gmake, against
# brim_glib, brim_libressl, brim_ncurses (terminfo), brim_utf8proc and
# brim_perl, after the recipe of Fedora (irssi 1.4.5-14). Install it in
# stage/brim_irssi and check it; run its unit tests (gmake check).
# "build.sh again": go on in the tree of the last run.
set -e
V=1.4.5
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) write their temporary files in
# TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_irssi
S=$D/stage/brim_irssi
B=/usr/brimbelle
W=$D/build/irssi
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
PKG_CONFIG_PATH=$B/lib32/pkgconfig:$B/share/pkgconfig
export PKG_CONFIG_PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
F="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196,1189"

if [ "$1" = again ] && [ -f $W/irssi-$V/config.status ]; then
	cd $W/irssi-$V
else
rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/irssi-$V.tar.xz | tar xf -
cd irssi-$V
# irssi-1.4.5-perl-locale.patch: from the 1.4 branch of Irssi after 1.4.5
#   (b6507ad, "restore locale if perl breaks it"): Perl 5.38 and later
#   (brim_perl 5.44) may reset the locale when the interpreter starts.
/usr/sbin/patch -p1 -s < $K/irssi-$V-perl-locale.patch
if [ -f $K/irssi-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/irssi-$V-irix.patch
fi
find . -name "*.orig" -print | xargs rm -f

# MIPSpro (c99): brim_perl is built with it, and the Perl part of Irssi
#   is compiled with the flags of perl (ExtUtils::Embed: -woff, -TARG...).
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   program (Irssi runs its DNS lookups in a child process, not threads,
#   but its libraries take libpthread).
# -diag_error 1035,1196,1189: #error, implicit declarations and unknown
#   escapes are errors (MIPSpro reads the "\e" of GNU C as "e", not ESC:
#   see the patch).
# -OPT:IEEE_NaN_inf=ON: comparisons with NaN and infinity as IEEE 754
#   says, as in every brimbelle program.
# CPPFLAGS: the term.h of brim_ncurses (in include/ncursesw) before the
#   one of IRIX (/usr/include), as the terminfo library found is
#   ncursesw.
# -Wl,-rpath: libtool takes a bare -rpath for its own option.
# PKG_CONFIG: the gmodule-2.0.pc and gthread-2.0.pc of brim_glib give
#   -pthread, which MIPSpro does not know, and -Wl,--export-dynamic, which
#   ld32 does not know (an IRIX program exports its symbols to the
#   modules it loads without it): a pkg-config that drops both, or
#   configure finds no gmodule and Irssi loads no module (/LOAD).
# The options of Fedora: --with-proxy (irssi-proxy module),
#   --enable-true-color; Perl built into irssi (the default: brim_perl
#   has only a static libperl.a), its modules (Irssi.pm and the XS
#   modules) in the site directory of brim_perl (it has no vendor
#   directory); no OTR (no libotr nor libgcrypt in brimbelle).
# --without-bot: botti (the bot without interface of Fedora) links the
#   Perl of Irssi, which needs the formats of fe-common, not in botti,
#   when Perl is built in (Fedora loads it as a module).
# --disable-silent-rules: the short lines of the Perl makefiles
#   (src/perl/Makefile_silent.pm) cut the pm_to_blib rule of the
#   MakeMaker of brim_perl (5.44, its rule on several lines) in two.
cat > $W/pkg-config <<'EOP'
#!/bin/sh
# pkg-config without -pthread (MIPSpro) and -Wl,--export-dynamic (ld32)
out=`/usr/brimbelle/bin/pkg-config "$@"` || exit $?
[ -n "$out" ] && echo "$out" | sed 's/-pthread//g; s/-Wl,--export-dynamic//g'
exit 0
EOP
chmod 755 $W/pkg-config
PKG_CONFIG=$W/pkg-config \
CC="c99 -n32" CFLAGS="$F" CPPFLAGS="-I$B/include/ncursesw -I$B/include" \
LDFLAGS="-L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --sysconfdir=$B/etc \
	--mandir=$B/share/man --disable-static --disable-dependency-tracking --disable-silent-rules \
	--with-textui --with-proxy --without-bot --with-perl=yes --with-perl-lib=site \
	--enable-true-color --with-otr=no \
	> $W/configure.out 2>&1 || { tail -30 $W/configure.out >&2; exit 1; }
sed -n '/^Building text frontend/,$p' $W/configure.out
if egrep 'module support : NO' $W/configure.out > /dev/null; then
	echo "build.sh: no module support" >&2; exit 1
fi
egrep "^#define (HAVE_LIBUTF8PROC|HAVE_OPENSSL|HAVE_IPV6|TERM_TRUECOLOR|HAVE_STATIC_PERL|PERL_USE_LIB|HAVE_GMODULE|USE_GREGEX)" irssi-config.h config.h 2>/dev/null || true
egrep "^LIBS = |^PERL_LDFLAGS = |^PERL_CFLAGS = |^TEXTUI_LIBS = " Makefile src/fe-text/Makefile 2>/dev/null | sort -u | cut -c1-300
fi

# -k: every error of the build at once
if gmake -k > $W/make.log 2>&1; then :; else
	egrep 'cc-[0-9]+ c99: ERROR|Error [0-9]|ld32: ERROR' $W/make.log | sort | uniq -c >&2
	tail -10 $W/make.log >&2
	exit 1
fi
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`"
egrep 'cc-[0-9]+ c99: WARNING' $W/make.log | sed 's/.*\(cc-[0-9]*\).*/\1/' | sort | uniq -c || true

# the unit tests of Irssi (tests/: GLib test programs)
if gmake check > $W/check.log 2>&1; then echo "gmake check: PASS"; else echo "gmake check: FAIL"; fi
egrep '^(PASS|FAIL|ERROR|SKIP|XFAIL|XPASS|# )' $W/check.log | sort | uniq -c | sort -rn | sed 30q || true

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -30 $W/install.log >&2; exit 1; }
cd $S$B
find . -name "*.la" -print | xargs rm -f
find . \( -name .packlist -o -name perllocal.pod \) -print | xargs rm -f
find . -name "*.bs" -size 0 -print | xargs rm -f
sh $D/tools/errnocheck.sh $S > $W/errno.list
# irssi has the libperl.a of brim_perl in it, built without
# _SGI_MP_SOURCE (its objects use the global errno, as /usr/brimbelle/bin/
# perl does, which has libpthread too): accepted when no object of Irssi
# itself uses the global errno. Perl and Irssi pass no errno to each
# other, and none of them calls strtoll, strtoull or strtoumax (which
# give back a stale errno to the global one: see tools/errnocheck.sh).
if egrep '/bin/irssi ' $W/errno.list > /dev/null; then
	for o in `find $W/irssi-$V/src -name '*.o' -print`; do
		if /usr/brimbelle/gcc-4.7/bin/nm $o | egrep ' U (errno|strtoll|strtoull|strtoumax)$' > /dev/null; then
			echo "build.sh: $o: global errno, or strtoll" >&2; exit 1
		fi
	done
	if /usr/brimbelle/gcc-4.7/bin/nm $B/lib/perl5/5.44.0/irix-n32-64int/CORE/libperl.a |
	    egrep ' U (strtoll|strtoull|strtoumax)$' > /dev/null; then
		echo "build.sh: libperl.a calls strtoll" >&2; exit 1
	fi
	echo "errno: irssi (the global errno of libperl.a only)"
	egrep -v '/bin/irssi ' $W/errno.list > $W/errno2.list || true
	mv $W/errno2.list $W/errno.list
fi
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in `find . -type f -print | sort`; do
	case "`file $f`" in *ELF*) ;; *) continue ;; esac
	echo "$f:" `elfdump -L $f | egrep 'SONAME|NEEDED|RPATH' | awk '{print $3}'`
	case "`elfdump -L $f | egrep RPATH || true`" in
	*build*|*stage*) echo "build.sh: $f: bad run path" >&2; exit 1 ;;
	esac
done | cut -c1-300
# no path of /usr/local, Nekoware or the build in the files; MIPSpro
# writes DWARF (the directory of each compilation) even without -g: the
# ELF files are checked as gendist ships them, stripped (strip -f)
for f in `find . -type f -print`; do
	g=$f
	case "`file $f`" in
	*ELF*) cp $f $W/strip.tmp; /usr/bin/strip -f $W/strip.tmp; g=$W/strip.tmp ;;
	esac
	if /usr/bin/strings -a $g | egrep "/usr/(local|nekoware)|$D/" > $W/paths.txt; then
		echo "build.sh: $f:" >&2; sort -u $W/paths.txt | sed 5q >&2; exit 1
	fi
done
# the XS modules of Irssi (lib/perl5) take the symbols of Perl from the
# irssi program, which has the libperl.a of brim_perl in it; the modules
# of Irssi (lib32/irssi/modules: the proxy) take those of Irssi from it;
# both take those of GLib and the others from the libraries that irssi
# loads (rld resolves a module against every object of the process)
sh $D/tools/symcheck.sh $S > $W/sym.list || true
for f in $S$B/bin/irssi `elfdump -Dl $S$B/bin/irssi | awk '/^\[[0-9]+\]/ { for (i = 1; i <= NF; i++) if ($i ~ /\.so/) { print $i; break } }'`; do
	case $f in
	/*) ;;
	*) if [ -f $B/lib32/$f ]; then f=$B/lib32/$f; else f=/usr/lib32/$f; fi ;;
	esac
	/usr/brimbelle/gcc-4.7/bin/nm -D --defined-only $f | awk 'NF >= 3 { print $NF }'
done | sort -u > $W/irssi.syms
perl -e 'open my $s, "<", shift or die; my %s = map { chomp; ($_, 1) } <$s>;
	while (<>) { my ($f, $y) = /^(\S+): (\S+)/; print unless $f =~ m{/perl5/|/irssi/modules/} && $y && $s{$y} }' \
	$W/irssi.syms $W/sym.list > $W/sym2.list
if [ -s $W/sym2.list ]; then
	echo "build.sh: symbols that no library defines:" >&2; cat $W/sym2.list >&2; exit 1
fi
echo "symbols: `wc -l < $W/sym.list | tr -d ' '` of the modules defined by irssi and the libraries it loads"
$S$B/bin/irssi --version
# the test on the loopback: plain IRC with a Perl script, and TLS, in an
# xterm on $DISPLAY (irctest.sh, ircd.pl, brimtest.pl)
if [ -n "$DISPLAY" ]; then sh $K/irctest.sh $S$B/bin/irssi; else echo "irctest.sh: no DISPLAY, not run"; fi

mkdir -p src/brim_irssi
cp $D/dl/irssi-$V.tar.xz $K/irssi-$V-perl-locale.patch $K/irctest.sh $K/ircd.pl \
	$K/brimtest.pl src/brim_irssi/
if [ -f $K/irssi-$V-irix.patch ]; then cp $K/irssi-$V-irix.patch src/brim_irssi/; fi
cd $S
find . \( -type f -o -type l \) -print | sort | egrep -v '/locale/|/man3/' | sed 60q
