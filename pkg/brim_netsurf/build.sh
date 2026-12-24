#!/bin/sh
# build.sh: build NetSurf 3.11 (framebuffer frontend on an SDL surface,
# and GTK 3 frontend) for brim_netsurf with gcc 4.7.4 (brim_gcc),
# brim_bash and brim_gmake, and install it in stage/brim_netsurf, with
# its icon for the IRIX desktop.
# After the IRIX port of Mattieu (NetSurf-IRIX.md, gcc 4.7, /usr/local),
# for /usr/brimbelle.
# The buildsystem, the libraries of NetSurf (static) and nsgenbind (a
# build tool, for the JavaScript bindings) go to build/netsurf/inst, a
# private prefix: netsurf-fb and netsurf-gtk3 have the libraries linked
# in, nothing of them is installed. The monkey frontend (no display) is
# built too, for the checks at the end; it is not installed.
set -e
V=3.11
D=${BRIM:-$HOME/brimbelle}
# the compilers (gcc: /var/tmp/cc*) write their temporary files in
# TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_netsurf
S=$D/stage/brim_netsurf
B=/usr/brimbelle
W=$D/build/netsurf
I=$W/inst
G=$B/gcc-4.7/bin
PATH=$I/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
# "build.sh again": build again in the tree of the last run, after a
# change of the IRIX patch out of the libraries, rather than from the
# start (1 h 40): the libraries in $I are kept; the sources unpacked and
# patched again aside, only the files that differ replace those of the
# tree, and gmake builds again only what depends on them. The rest
# (install, tests, checks) is the same.
A=
[ "$1" = again ] && A=1

if [ -n "$A" ]; then
	if [ ! -d $W/netsurf-all-$V/netsurf ] || [ ! -f $I/lib/libcss.a ]; then
		echo "build.sh: again: no build tree" >&2; exit 1
	fi
	rm -rf $W/fresh
	mkdir $W/fresh
	cd $W/fresh
	gzip -dc $D/dl/netsurf-all-$V.tar.gz | tar xf -
	cd netsurf-all-$V
	/usr/sbin/patch -p1 -s < $K/netsurf-all-$V-irix.patch
	find . -name '*.orig' -print | xargs rm -f
	for f in `find . -type f -print`; do
		if cmp -s $f $W/netsurf-all-$V/$f; then :; else
			echo "build.sh: again: $f"
			mkdir -p `dirname $W/netsurf-all-$V/$f`
			cp $f $W/netsurf-all-$V/$f
		fi
	done
	cd $W/netsurf-all-$V
	rm -rf $W/fresh
else
rm -rf $W
mkdir -p $W/bin $I
cd $W
# the install of IRIX does not have the syntax of GNU install (-d, -m,
# -T): install-sh of automake, taken from the m4 source
gzip -dc $D/dl/m4-1.4.21.tar.gz | tar xf - m4-1.4.21/build-aux/install-sh
mv m4-1.4.21/build-aux/install-sh bin/install-sh
rm -rf m4-1.4.21
chmod 755 bin/install-sh
gzip -dc $D/dl/netsurf-all-$V.tar.gz | tar xf -
cd netsurf-all-$V
/usr/sbin/patch -p1 -s < $K/netsurf-all-$V-irix.patch
find . -name '*.orig' -print | xargs rm -f
fi

# CFLAGS and LDFLAGS through the environment: on the command line they
# would override the "CFLAGS +=" of the NetSurf makefiles.
# -D_SGI_SOURCE: the SGI and BSD interfaces, which -std=c99 hides.
# -D_SGI_MP_SOURCE: errno is (*__oserror()): libcurl and LibreSSL bring
#   libpthread (tools/errnocheck.sh).
# -Werror=implicit-function-declaration: as -diag_error 1196 for MIPSpro.
# -mips4 -mtune=r12000: any MIPS IV system, scheduled for the R12000.
# BUILD and HOST given: the buildsystem would ask "$(CC) -dumpmachine".
CFLAGS="-mabi=n32 -mips4 -mtune=r12000 -O2 -D_SGI_SOURCE -D_SGI_MP_SOURCE"
CFLAGS="$CFLAGS -Werror=implicit-function-declaration -I$I/include -I$B/include"
LDFLAGS="-mabi=n32 -L$I/lib -L$B/lib32 -Wl,-rpath,$B/lib32"
PKG_CONFIG_PATH=$I/lib/pkgconfig:$B/lib32/pkgconfig
export CFLAGS LDFLAGS PKG_CONFIG_PATH
M="gmake INSTALL=$W/bin/install-sh CC=$G/gcc BUILD_CC=$G/gcc BUILD=mips-sgi-irix6.5 HOST=mips-sgi-irix6.5"

if [ -z "$A" ]; then
$M -C buildsystem install PREFIX=$I
# libnslog left out, as in the notes of Mattieu (NETSURF_USE_NSLOG := NO)
for c in libwapcaplet libparserutils libhubbub libdom libcss libnsbmp \
	libnsgif libnsutils libutf8proc libnspsl libsvgtiny libnsfb nsgenbind; do
	echo "build.sh: $c"
	$M -C $c PREFIX=$I
	$M -C $c PREFIX=$I install
done
fi
# libparserutils must use GNU libiconv (the iconv of the IRIX libc knows
# neither ISO-8859-1 nor WINDOWS-1252), libnsfb must have its SDL surface
nm $I/lib/libparserutils.a > $W/nm.out
if egrep 'libiconv_open' $W/nm.out > /dev/null; then :; else
	echo "build.sh: libparserutils does not use GNU libiconv" >&2; exit 1
fi
nm $I/lib/libnsfb.a > $W/nm.out
if egrep 'sdl_initialise' $W/nm.out > /dev/null; then :; else
	echo "build.sh: libnsfb has no SDL surface" >&2; exit 1
fi

# NetSurf itself: from netsurf/, never from the top directory (its
# Makefile would build every library again, libnslog included).
# PREFIX is the one of the installation: the path of the resources
# (/usr/brimbelle/share/netsurf) is compiled in.
cd netsurf
$M TARGET=monkey PREFIX=$B
$M TARGET=framebuffer PREFIX=$B
rm -rf $S
$M TARGET=framebuffer PREFIX=$B DESTDIR=$S install
mkdir -p $S$B/share/man/man1
cp docs/netsurf-fb.1 $S$B/share/man/man1/netsurf-fb.1
chmod 644 $S$B/share/man/man1/netsurf-fb.1
# the GTK 3 frontend (nsgtk3, installed as netsurf-gtk3), its resources
# in share/netsurf-gtk (Makefile.config of the patch; its UI, pictures
# and Messages are also compiled in, as GResources). Its install rule
# runs "install" (install-sh here) and GNU tar (-C, -h: brim_tar).
# its window icon, netsurf.xpm, goes into a GResource through gdk-pixbuf,
# which has no XPM loader here: written again as a PNG (xpm2png.pl)
perl $K/xpm2png.pl frontends/gtk/res/netsurf.xpm frontends/gtk/res/netsurf-icon.png
$M TARGET=gtk3 PREFIX=$B
ln -s install-sh $W/bin/install
PATH=$W/bin:$PATH $M TARGET=gtk3 PREFIX=$B DESTDIR=$S install > $W/gtk-install.out
rm $W/bin/install
# its man page names it netsurf-gtk
sed "s/^\.Nm netsurf-gtk\$/.Nm netsurf-gtk3/" docs/netsurf-gtk.1 > $S$B/share/man/man1/netsurf-gtk3.1
chmod 644 $S$B/share/man/man1/netsurf-gtk3.1

# the monkey frontend (no display) against a small HTTP server on
# 127.0.0.1: title of a page, User-Agent (the C99 snprintf of the patch),
# JavaScript off by default and on with --enable_javascript=1
cat > $W/srv.pl <<'EOC'
use strict; use warnings; use IO::Socket::INET;
my ($port, $log) = @ARGV;
my %page = (
	'/' => '<html><head><title>OK IRIX</title></head><body><p>brimbelle</p></body></html>',
	'/js' => '<html><head><script>document.write("<title>JS on<\/title>");</script>'
		. '<noscript></noscript></head><body><p>x</p></body></html>',
);
my $s = IO::Socket::INET->new(LocalAddr => '127.0.0.1', LocalPort => $port,
	Listen => 5, ReuseAddr => 1) or die "srv.pl: $!\n";
open my $l, '>', $log or die "$log: $!\n";
select((select($l), $| = 1)[0]);
alarm 300;
while (my $c = $s->accept) {
	my ($req, $ua) = ('', '');
	while (<$c>) {
		$req = $1 if !$req && /^(GET \S+)/;
		$ua = $1 if /^User-Agent:\s*(.*?)\r?$/i;
		last if /^\r?$/;
	}
	print $l "$req | $ua\n";
	my ($p) = $req =~ /^GET (\S+)/;
	my $b = defined $p ? $page{$p} : undef;
	if (defined $b) {
		print $c "HTTP/1.0 200 OK\r\nContent-Type: text/html\r\nContent-Length: "
			. length($b) . "\r\n\r\n$b";
	} else {
		print $c "HTTP/1.0 404 Not Found\r\nContent-Length: 0\r\n\r\n";
	}
	close $c;
}
EOC
P=`expr 18000 + $$ % 1000`
rm -rf $W/home
mkdir $W/home
perl $W/srv.pl $P $W/srv.log &
s=$!
trap "kill $s 2> /dev/null" 0
sleep 2
for t in "/ a" "/js b" "/js c --enable_javascript=1"; do
	set -- $t
	u=$1; o=$2; shift 2
	( echo 'WINDOW NEW'; sleep 4
	  echo "WINDOW GO 0 http://127.0.0.1:$P$u"; sleep 15
	  echo 'QUIT' ) | HOME=$W/home ./nsmonkey "$@" > $W/monkey-$o.out 2>&1 || true
	egrep 'WINDOW TITLE' $W/monkey-$o.out | sed 1q | sed "s|^|build.sh: monkey $u $*: |"
done
kill $s
trap - 0
cat $W/srv.log
if egrep 'WINDOW TITLE WIN 0 STR OK IRIX$' $W/monkey-a.out > /dev/null; then :; else
	echo "build.sh: monkey: no title for /" >&2; cat $W/monkey-a.out >&2; exit 1
fi
if egrep 'STR JS on$' $W/monkey-b.out > /dev/null; then
	echo "build.sh: monkey: JavaScript on by default" >&2; exit 1
fi
if egrep 'STR JS on$' $W/monkey-c.out > /dev/null; then :; else
	echo "build.sh: monkey: JavaScript does not run" >&2; cat $W/monkey-c.out >&2; exit 1
fi
if egrep '^GET / \| Mozilla/5\.0 \(IRIX64\) NetSurf/3\.11$' $W/srv.log > /dev/null; then :; else
	echo "build.sh: wrong User-Agent" >&2; exit 1
fi

# the icon of the IRIX desktop (netsurf.ftr, netsurf.fti, made by Mattieu)
# and its links in the Icon Catalog (Applications and WebTools pages),
# relative as the others there (a link takes its type from its own name:
# glob("NetSurf"), glob("NetSurf-GTK") for the GTK frontend)
mkdir -p $S/usr/lib/filetype/install/iconlib
cp $K/netsurf.ftr $S/usr/lib/filetype/install/netsurf.ftr
cp $K/netsurf.fti $S/usr/lib/filetype/install/iconlib/netsurf.fti
chmod 644 $S/usr/lib/filetype/install/netsurf.ftr $S/usr/lib/filetype/install/iconlib/netsurf.fti
for p in Applications WebTools; do
	mkdir -p $S/usr/lib/desktop/iconcatalog/pages/C/$p
	ln -s ../../../../../../brimbelle/bin/netsurf-fb \
		$S/usr/lib/desktop/iconcatalog/pages/C/$p/NetSurf
	ln -s ../../../../../../brimbelle/bin/netsurf-gtk3 \
		$S/usr/lib/desktop/iconcatalog/pages/C/$p/NetSurf-GTK
done
# the rule compiled as /usr/lib/filetype would, with the icons it includes
T=$W/ftr
rm -rf $T
mkdir -p $T/install/iconlib $T/iconlib
cp /usr/lib/filetype/iconlib/generic.exec.open.fti /usr/lib/filetype/iconlib/generic.exec.closed.fti $T/iconlib/
cp $K/netsurf.ftr $T/install/
cp $K/netsurf.fti $T/install/iconlib/
if (cd $T/install && /usr/sbin/fftr netsurf.ftr -o ../netsurf.otr) > $W/fftr.out 2>&1; then :; else
	echo "build.sh: fftr:" >&2; cat $W/fftr.out >&2; exit 1
fi
if [ -s $W/fftr.out ]; then
	echo "build.sh: fftr:" >&2; cat $W/fftr.out >&2; exit 1
fi

cd $S$B
/usr/bin/strip bin/netsurf-fb bin/netsurf-gtk3
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for p in netsurf-fb netsurf-gtk3; do
	elfdump -L bin/$p | egrep 'NEEDED|RPATH' > $W/elf.out
	echo "build.sh: $p:"
	cat $W/elf.out
	if egrep 'RPATH' $W/elf.out | egrep -v 'RPATH +/usr/brimbelle/lib32$' > /dev/null; then
		echo "build.sh: $p: wrong RPATH" >&2; exit 1
	fi
done
mkdir -p src/brim_netsurf
cp $D/dl/netsurf-all-$V.tar.gz $K/netsurf-all-$V-irix.patch $K/mkfti.py $K/xpm2png.pl \
	src/brim_netsurf/
