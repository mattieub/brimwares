#!/bin/sh
# build.sh: build fontconfig 2.15.0 for brim_fontconfig with MIPSpro,
# brim_bash and brim_gmake, against brim_freetype and brim_expat, and
# install it in stage/brim_fontconfig.
set -e
V=2.15.0
DJ=2.37
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*) write their temporary files in
# TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_fontconfig
S=$D/stage/brim_fontconfig
B=/usr/brimbelle
W=$D/build/fontconfig
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
PKG_CONFIG_PATH=$B/lib32/pkgconfig
export PKG_CONFIG_PATH

rm -rf $W
mkdir -p $W/bin
cd $W
# fontconfig 2.16 and later need Python 3 to build (fc-case, fc-lang),
# 2.18 also Meson. 2.15.0 ships fccase.h and fclang.h already made, and
# its configure only asks Python for its version (AM_PATH_PYTHON): a
# python3 that answers it, and stops the build if gmake ever runs one of
# the scripts of fontconfig
cat > $W/bin/python3 <<'EOP'
#!/bin/sh
case "$1" in
-c) exit 0 ;;
esac
echo "build.sh: no python3 on IRIX, called with: $*" >&2
exit 1
EOP
chmod 755 $W/bin/python3
xz -dc $D/dl/fontconfig-$V.tar.xz | tar xf -
cd fontconfig-$V
# src/fcatomic.h: the atomic operations of MIPSpro; src/fcint.h: no
# __builtin_expect in MIPSpro; src/fccfg.c: /usr/brimbelle/share, not
# /usr/local/share, when XDG_DATA_DIRS is not set; test/*.c: setenv by
# putenv (IRIX has no setenv)
GIT_CEILING_DIRECTORIES=$D/build git apply -p1 $K/fontconfig-$V-irix.patch

# for gmake check: run-test.sh is a bash script (the harness runs it with
# sh), and uses commands of GNU that IRIX does not have: mktemp, md5sum,
# touch -d @EPOCH, stat -c; small ones in perl, in $W/bin, for the tests
# only
cat > $W/bin/mktemp <<'EOP'
#!/usr/brimbelle/bin/perl
# mktemp [-d] TEMPLATE, for the tests of fontconfig: IRIX has no mktemp(1)
use File::Temp qw(tempfile tempdir);
my $d = (@ARGV && $ARGV[0] eq "-d") ? shift : "";
die "mktemp: only mktemp [-d] TEMPLATE\n" unless @ARGV == 1;
if ($d) {
	print tempdir($ARGV[0]), "\n";
} else {
	my ($fh, $n) = tempfile($ARGV[0]);
	close $fh;
	print "$n\n";
}
EOP
cat > $W/bin/md5sum <<'EOP'
#!/usr/brimbelle/bin/perl
# md5sum of the standard input (GNU md5sum), for the tests of fontconfig
use Digest::MD5;
binmode STDIN;
print Digest::MD5->new->addfile(*STDIN)->hexdigest, "  -\n";
EOP
cat > $W/bin/touch <<'EOP'
#!/usr/brimbelle/bin/perl
# touch -d @EPOCH FILE... (GNU touch), for the tests of fontconfig; any
# other use goes to the touch of IRIX
if (@ARGV >= 3 && $ARGV[0] eq "-d" && $ARGV[1] =~ /^\@(\d+)$/) {
	my $t = $1;
	splice @ARGV, 0, 2;
	utime $t, $t, @ARGV or die "touch: $!\n";
	exit 0;
}
exec "/usr/bin/touch", @ARGV;
EOP
cat > $W/bin/stat <<'EOP'
#!/usr/brimbelle/bin/perl
# stat -c FORMAT FILE... (GNU stat: %n %s %y %Y %z %Z), for the tests of
# fontconfig: IRIX has no stat(1)
use POSIX qw(strftime);
die "stat: only stat -c FORMAT FILE...\n" unless @ARGV >= 3 && $ARGV[0] eq "-c";
shift;
my $f = shift;
for my $n (@ARGV) {
	my @s = stat $n or die "stat: $n: $!\n";
	my %v = (n => $n, s => $s[7], Y => $s[9], Z => $s[10],
		y => strftime("%Y-%m-%d %H:%M:%S", localtime $s[9]),
		z => strftime("%Y-%m-%d %H:%M:%S", localtime $s[10]));
	(my $o = $f) =~ s/%([nsyYzZ])/$v{$1}/g;
	print "$o\n";
}
EOP
chmod 755 $W/bin/mktemp $W/bin/md5sum $W/bin/touch $W/bin/stat
# DejaVu (test only): for the "MT-safe global config" test of run-test.sh
# (test-crbug1004254, threads), which downloads Noto from the network
# with curl, and for the tests of the staged programs below
mkdir -p $W/fonts
bzip2 -dc $D/dl/dejavu-fonts-ttf-$DJ.tar.bz2 | (cd $W/fonts && tar xf - \
	dejavu-fonts-ttf-$DJ/ttf/DejaVuSans.ttf \
	dejavu-fonts-ttf-$DJ/ttf/DejaVuSansMono.ttf \
	dejavu-fonts-ttf-$DJ/ttf/DejaVuSerif.ttf)
sed -e "s|^\(  *\)curl -s -o \"\$FONTDIR\"/noto.zip .*\$|\1cp $W/fonts/dejavu-fonts-ttf-$DJ/ttf/*.ttf \"\$FONTDIR\"|" \
	-e '/unzip noto.zip/d' test/run-test.sh > test/run-test.sh.new
if egrep 'curl|unzip' test/run-test.sh.new > /dev/null; then
	echo "build.sh: run-test.sh still downloads" >&2; exit 1
fi
mv test/run-test.sh.new test/run-test.sh
chmod 755 test/run-test.sh

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (any program may load it with libpthread).
# -diag_error 1035,1196: #error and implicit declarations are errors.
# the fonts: $B/share/fonts, and the outline fonts of IRIX (Type1, CID);
#   not its bitmap fonts (the X server draws them; the programs of Xft
#   want outline fonts, and 650 .pcf.Z files are slow to scan) nor
#   Speedo (FreeType no longer reads it).
# --disable-cache-build: no fc-cache in DESTDIR; the exitop of
#   brim_fontconfig.sw.eoe builds the cache of the system.
CC="c99 -n32" \
CFLAGS="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196" \
LDFLAGS="-L$B/lib32 -Wl,-rpath,$B/lib32" \
PYTHON=$W/bin/python3 \
bash ./configure --prefix=$B --libdir=$B/lib32 --sysconfdir=$B/etc \
	--localstatedir=$B/var --mandir=$B/share/man \
	--disable-dependency-tracking --enable-shared --enable-static \
	--disable-nls --disable-docbook --disable-cache-build \
	--with-default-fonts=$B/share/fonts \
	--with-add-fonts=/usr/lib/X11/fonts/Type1,/usr/lib/X11/fonts/CID \
	> $W/configure.log 2>&1 || { tail -30 $W/configure.log >&2; exit 1; }
egrep 'atomic|pthread|Python|expat|freetype2|bitmap|cache dir' $W/configure.log || true
gmake > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
if (PATH=$W/bin:$PATH; export PATH; gmake check SH_LOG_COMPILER=bash) > $W/check.log 2>&1; then
	echo "gmake check: passed"
	egrep '^(PASS|FAIL|XFAIL|XPASS|SKIP|ERROR|# [A-Z])' $W/check.log || true
	egrep '^(Running|No |.*skip)' test/run-test.log || true
else
	egrep '^(PASS|FAIL|XFAIL|XPASS|SKIP|ERROR|# [A-Z])' $W/check.log >&2 || true
	tail -20 test/run-test.log >&2
	echo "build.sh: gmake check failed" >&2
	exit 1
fi
rm -rf $TMPDIR/fontconfig.*

rm -rf $S
# PYTHON=: : conf.d/link_confs.py (Python) makes the links of conf.d; they
# are made below
gmake install DESTDIR=$S PYTHON=: > $W/install.log 2>&1 || {
	tail -30 $W/install.log >&2; exit 1; }
# the links of conf.d, as link_confs.py: CONF_LINKS of conf.d/Makefile
cd conf.d
links=`printf 'include Makefile\nbrim-links:\n\t@echo $(CONF_LINKS)\n' | gmake -s -f - brim-links`
for l in $links; do
	if [ ! -f $S$B/share/fontconfig/conf.avail/$l ]; then
		echo "build.sh: no conf.avail/$l" >&2; exit 1
	fi
	ln -s ../../../share/fontconfig/conf.avail/$l $S$B/etc/fonts/conf.d/$l
done
cd ..
# libtool cannot relink the programs for DESTDIR while libfontconfig is
# not installed in $B/lib32: it installs its wrapper scripts. Link them
# again with the run path $B/lib32 only (libtool's adds the build
# directory).
for p in `cd $S$B/bin && ls`; do
	(cd $p && rm -f $p .libs/$p .libs/$p.inst &&
	L=`gmake V=1 $p 2>&1 | sed -n 's/^libtool: link: //p'` &&
	L=`echo "$L" | sed "s| -o \.libs/$p | -o .libs/$p.inst |; s|-Wl,-rpath -Wl,[^ ]*|-Wl,-rpath -Wl,$B/lib32|g"` &&
	eval "$L" && cp .libs/$p.inst $S$B/bin/$p && chmod 755 $S$B/bin/$p)
done
cd $S$B
rm -f lib32/*.la
rm -rf share/doc share/gettext
# libtool installs them 0644; IRIX shared objects are usually 0755
chmod 755 lib32/libfontconfig.so.*.*
file bin/* lib32/libfontconfig.so.*
ls -l etc/fonts/conf.d | sed -n 2,4p
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in lib32/libfontconfig.so.*.* bin/*; do
	r=`elfdump -L $f | egrep RPATH`
	case "$r" in
	*build*) echo "build.sh: $f: $r" >&2; exit 1 ;;
	esac
done
for f in lib32/libfontconfig.so.*.* bin/fc-cache; do
	echo "== $f"; elfdump -L $f | egrep 'SONAME|RPATH|NEEDED'
done

# the staged programs, with the outline fonts of IRIX and DejaVu, and
# the conf.d of the package: time of a first fc-cache, then matches
mkdir -p $W/cache
cat > $W/fonts.conf <<EOC
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig>
	<dir>/usr/lib/X11/fonts/Type1</dir>
	<dir>/usr/lib/X11/fonts/CID</dir>
	<dir>$W/fonts</dir>
	<cachedir>$W/cache</cachedir>
	<include ignore_missing="yes">$S$B/etc/fonts/conf.d</include>
</fontconfig>
EOC
(
FONTCONFIG_FILE=$W/fonts.conf
LD_LIBRARYN32_PATH=$S$B/lib32
export FONTCONFIG_FILE LD_LIBRARYN32_PATH
cd $S$B/bin
echo "== fc-cache (empty cache)"; /usr/bin/time ./fc-cache
echo "== fc-cache (valid cache)"; /usr/bin/time ./fc-cache
echo "== fc-list: `./fc-list | wc -l` fonts, `./fc-list :lang=fr family | wc -l` for French"
./fc-list : family style fontformat | sort | sed -n '1,6p'
for p in monospace sans-serif serif Courier Helvetica Times 'Utopia:bold' \
	'Swiss721' 'DejaVu Sans Mono:bold'; do
	printf '%-24s ' "$p"; ./fc-match "$p"
done
echo "== fc-list (valid cache)"; /usr/bin/time ./fc-list > /dev/null
echo "== test-pthread (threads over FcFontList)"
$W/fontconfig-$V/test/test-pthread 2>&1 | tail -3
)
mkdir -p src/brim_fontconfig
cp $D/dl/fontconfig-$V.tar.xz $K/fontconfig-$V-irix.patch src/brim_fontconfig/
find . \( -type f -o -type l \) -print | sort | egrep -v '/man3/'
echo "`ls share/man/man3 | wc -l` pages in share/man/man3"
