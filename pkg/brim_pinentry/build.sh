#!/bin/sh
# build.sh: build pinentry 1.3.3 (the dialogs in which gpg-agent asks a
# passphrase or a PIN) for brim_pinentry with MIPSpro,
# against brim_libgpg_error and brim_libassuan (installed, or their
# stages through tools/overlay.sh) and brim_ncurses, and install it in
# stage/brim_pinentry: pinentry-curses (in a terminal: xterm, the
# console) and pinentry-tty (a plain prompt, for a terminal that curses
# cannot draw on: pinentry-program in gpg-agent.conf), pinentry being a
# link to pinentry-curses. No graphical pinentry: GTK 2, Qt, FLTK and EFL
# are not in brimbelle, and the GNOME 3 one needs gcr (and so no
# --enable-fallback-curses, the curses dialog of a graphical pinentry
# without X).
# Tests of the staged programs: the Assuan protocol on stdin/stdout, and
# a passphrase typed in each dialog in a pseudo-terminal (pintest.exp,
# with brim_expect).
# "build.sh again": go on in the tree of the last run.
set -e
V=1.3.3
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_pinentry
S=$D/stage/brim_pinentry
B=/usr/brimbelle
W=$D/build/pinentry
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
OVERLAY="brim_libgpg_error brim_libassuan"
. $D/tools/overlay.sh
pfx() { case " $OVUSED " in *" $1 "*) echo $OV ;; *) echo $B ;; esac; }
# MIPSpro, as the other GnuPG packages (see brim_libgpg_error)
F="-n32 -mips4 -TARG:proc=r12000 -O2 -OPT:IEEE_NaN_inf=ON -D_SGI_MP_SOURCE -diag_error 1035,1196,1189"

if [ "$1" = again ] && [ -f $W/pinentry-$V/config.status ]; then
	cd $W/pinentry-$V
else
rm -rf $W
mkdir -p $W
cd $W
bunzip2 -c $D/dl/pinentry-$V.tar.bz2 | tar xf -
cd pinentry-$V
if [ -f $K/pinentry-$V-irix.patch ]; then
	/usr/sbin/patch -p1 -s < $K/pinentry-$V-irix.patch
	find . -name "*.orig" -print | xargs rm -f
fi
# --with-ncurses-include-dir: the ncurses of brim_ncurses (wide
#   characters: ncursesw), not the curses of IRIX.
# --disable-pinentry-*: no graphical toolkit for it (see above).
CC="c99 -n32" CFLAGS="$F" CPPFLAGS="-I$OV/include -I$B/include" \
LDFLAGS="-L$OV/lib32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --mandir=$B/share/man \
	--disable-dependency-tracking --disable-silent-rules \
	--with-libgpg-error-prefix=`pfx brim_libgpg_error` \
	--with-libassuan-prefix=`pfx brim_libassuan` \
	--enable-pinentry-curses --disable-fallback-curses --enable-pinentry-tty \
	--disable-pinentry-gtk2 --disable-pinentry-gnome3 --disable-libsecret \
	--disable-pinentry-qt5 --disable-pinentry-qt --disable-pinentry-qt4 \
	--disable-pinentry-tqt --disable-pinentry-fltk --disable-pinentry-efl \
	--disable-pinentry-emacs --disable-inside-emacs \
	--with-libiconv-prefix=$B \
	> $W/configure.out 2>&1 || { tail -30 $W/configure.out >&2; exit 1; }
sed -n '/Pinentry v/,$p' $W/configure.out | sed 30q
fi

if gmake > $W/make.log 2>&1; then :; else
	egrep 'error:|c99: ERROR|Error [0-9]|\*\*\*' $W/make.log | sort | uniq -c | sed 30q >&2
	tail -25 $W/make.log >&2
	exit 1
fi
echo "warnings: `egrep -c 'cc-[0-9]+ c99: WARNING' $W/make.log || true`"
egrep 'cc-[0-9]+ c99: WARNING' $W/make.log | sed 's/.*\(cc-[0-9]*\) c99: WARNING File = \([^,]*\),.*/\1 \2/' | sort | uniq -c | sort -rn | sed 40q || true

rm -rf $S
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -30 $W/install.log >&2; exit 1; }
. $D/tools/stagecheck.sh

# the staged programs on the Assuan protocol: their version, their
# flavor, an option, and the end of the session
mkdir -p $W/t
cd $W/t
for p in pinentry-curses pinentry-tty; do
	(
	_RLDN32_ROOT=$S:$OVROOT:/
	export _RLDN32_ROOT
	printf 'GETINFO version\nGETINFO flavor\nOPTION ttytype=xterm\nBYE\n' |
		perl -e 'alarm 30; exec @ARGV' $S$B/bin/$p
	) > $p.out 2>&1 || true
	echo "$p:" `cat $p.out`
	egrep "^D $V\$" $p.out > /dev/null && egrep '^D (curses|tty)' $p.out > /dev/null &&
		[ `egrep -c '^OK' $p.out` -ge 4 ] ||
		{ echo "build.sh: $p does not answer as it should" >&2; exit 1; }
done
# a passphrase typed in each dialog, in a pseudo-terminal (pintest.exp,
# with brim_expect): the commands of gpg-agent, GETPIN, the passphrase
# typed, and its return (D) on the Assuan side
for p in pinentry-tty pinentry-curses; do
	(
	_RLDN32_ROOT=$S:$OVROOT:/
	export _RLDN32_ROOT
	perl -e 'alarm 90; exec @ARGV' $B/bin/expect -f $K/pintest.exp $S$B/bin/$p
	) > $p-dialog.out 2>&1 || true
	if egrep '^pintest: ok' $p-dialog.out > /dev/null; then
		echo "$p: a passphrase typed in its dialog came back: ok"
	else
		echo "build.sh: $p: the passphrase test failed" >&2
		tail -5 $p-dialog.out >&2
		exit 1
	fi
done
ls -l $S$B/bin/pinentry

cd $S$B
mkdir -p src/brim_pinentry
cp $D/dl/pinentry-$V.tar.bz2 $K/pintest.exp src/brim_pinentry/
if [ -f $K/pinentry-$V-irix.patch ]; then cp $K/pinentry-$V-irix.patch src/brim_pinentry/; fi
cd $S
find . \( -type f -o -type l \) -print | sort | egrep -v '/locale/'
