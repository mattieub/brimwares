#!/bin/sh
# build.sh: build git 2.56.1 for brim_git with brim_gcc and install it in
# stage/brim_git. CHECK=1 also runs the test suite (gmake test): output in
# build/git/check.log. Needs brim_perl, brim_curl, brim_zlib, brim_pcre2
# and brim_libiconv installed.
set -e
V=2.56.1
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_git
S=$D/stage/brim_git
B=/usr/brimbelle
W=$D/build/git
G=$B/gcc-4.7/bin/gcc
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/git-$V.tar.gz | tar xf -
# git's Makefile wants a BSD-style install (-d, several files to a
# directory): IRIX has none; the install-sh of the OpenSSH source does it
gzip -dc $D/dl/openssh-10.6p2.tar.gz | tar xf - openssh-10.6p2/install-sh
mv openssh-10.6p2/install-sh $W/install-sh
rm -rf openssh-10.6p2
chmod 755 $W/install-sh
cd git-$V
# run-command.c: atfork_parent() is also an IRIX function (<unistd.h>);
# tools/generate-script.sh: $( ) in a /bin/sh script (see the patch).
# Only the .orig files that patch makes are removed: the archive has one
# of its own (t/t4256/1/mailinfo.c.orig, a test file).
find . -name '*.orig' -print | sort > $W/orig.before
patch -p1 -s < $K/git-$V-irix.patch
find . -name '*.orig' -print | sort | comm -13 $W/orig.before - | xargs rm -f
rm -f $W/orig.before
test -f t/t4256/1/mailinfo.c.orig

# gcc, not MIPSpro: git has 169 arrays of structures initialized by
# designated index, the pattern of the MIPSpro 7.4.4m bug 1 (brimbelle
# tools/mipspro), and config.mak.uname already reports a MIPSpro crash.
# config.mak.uname (IRIX64) adds NO_SETENV, NO_UNSETENV, NO_STRCASESTR,
# NO_MEMMEM, NO_MKDTEMP, NO_MMAP, NO_REGEX, SNPRINTF_RETURNS_BOGUS and
# NEEDS_LIBGEN. NO_MMAP is taken back: it avoids a crash of git built by
# MIPSpro without pthreads; brim_git is built by gcc, with pthreads.
# _SGI_MP_SOURCE: errno is the errno of the thread, (*__oserror()), in
# every file. Without it, git-compat-util.h (no _XOPEN_SOURCE on IRIX)
# leaves the global errno to most files, while those that include
# <pthread.h> (which defines _SGI_MP_SOURCE on IRIX) get the errno of
# the thread: an error set in one is not seen in the other
# (core.fsyncMethod=batch, clone of a symlinked objects directory), and
# strtoull(), which saves and gives back the errno of the thread, leaves
# a stale value in the global one after a success (reftable fsck,
# test-tool cache-entry).
# FREAD_READS_DIRECTORIES: the IRIX fopen() opens a directory for
# reading (the read then fails with EISDIR); git checks it itself.
cat > config.mak <<X
CC = $G -mabi=n32 -mips4
CFLAGS = -O2 -mtune=r12000 -std=gnu99 -D_SGI_MP_SOURCE
FREAD_READS_DIRECTORIES = UnfortunatelyYes
LDFLAGS = -L$B/lib32 -Wl,-rpath,$B/lib32
prefix = $B
# libraries in lib32 (n32): ZLIB_PATH/lib, ICONVDIR/lib...
lib = lib32
# git version --build-options: "mips", not the IP30 of uname -m
HOST_CPU = mips
mandir = $B/share/man
INSTALL = $W/install-sh
SHELL_PATH = $B/bin/bash
TEST_SHELL_PATH = $B/bin/bash
PERL_PATH = $B/bin/perl
# Rust is optional until git 3.0 (no Rust for IRIX)
NO_RUST = YesPlease
NO_GETTEXT = YesPlease
NO_TCLTK = YesPlease
NO_PYTHON = YesPlease
# gitweb needs CGI.pm, no longer part of perl, and a web server
NO_GITWEB = YesPlease
# git-http-push (WebDAV) needs expat
NO_EXPAT = YesPlease
# libcrypto is not needed: SHA-1 with collision detection and SHA-256
# are git's own; imap-send goes through libcurl
NO_OPENSSL = YesPlease
CURL_CONFIG = $B/bin/curl-config
ZLIB_PATH = $B
USE_LIBPCRE2 = YesPlease
LIBPCRE2DIR = $B
NEEDS_LIBICONV = YesPlease
ICONVDIR = $B
# symbolic links rather than hard links (inst copies each hard link)
INSTALL_SYMLINKS = YesPlease
NO_INSTALL_HARDLINKS = YesPlease
# empty: undoes the NO_MMAP of config.mak.uname
NO_MMAP =
X

# the sub-makes (templates) run their recipes with /bin/sh, which the IRIX
# one fails: SHELL on the command line goes down to them
M="gmake SHELL=$B/bin/bash"
$M V=1 all > $W/make.log 2>&1 || { tail -30 $W/make.log; exit 1; }

# a first check of the built git: a repository, commits, log, grep -P
# (PCRE2), gc and fsck, with a HOME of its own (no ~/.gitconfig)
R=$W/tmp/repo
mkdir -p $R
x=`cd $R && HOME=$W/tmp && export HOME && \
	$W/git-$V/bin-wrappers/git init -q -b main . && \
	$W/git-$V/bin-wrappers/git config user.name brimbelle && \
	$W/git-$V/bin-wrappers/git config user.email brimbelle@localhost && \
	echo "hello IRIX" > a && $W/git-$V/bin-wrappers/git add a && \
	$W/git-$V/bin-wrappers/git commit -q -m one && \
	echo "second line" >> a && $W/git-$V/bin-wrappers/git commit -q -a -m two && \
	$W/git-$V/bin-wrappers/git gc -q && $W/git-$V/bin-wrappers/git fsck --strict --no-progress && \
	$W/git-$V/bin-wrappers/git grep -P -c "^(?:hello|second)" HEAD -- a && \
	$W/git-$V/bin-wrappers/git log --format=%s | tr "\n" " " || true`
case "$x" in
"HEAD:a:2"*"two one ") echo "check: $x" ;;
*) echo "build.sh: the built git fails its first check: $x" >&2; exit 1 ;;
esac

if [ -n "$CHECK" ]; then
	touch $W/tmp/marker
	# the steps of gmake test, without its last one (gmake clean deletes
	# t/test-results and the trash directories of the failed scripts),
	# then the unit tests (clar), which gmake test does not run. About
	# 6 h 20 min on a 400 MHz R12000 (1059 scripts).
	(
	cd t
	$M pre-clean check-meson test-lint check-chainlint check-greplint ||
		echo "build.sh: the test lint failed"
	GIT_TEST_EXT_CHAIN_LINT=0
	export GIT_TEST_EXT_CHAIN_LINT
	for s in t[0-9][0-9][0-9][0-9]-*.sh; do
		echo "*** $s ***"
		$B/bin/bash $s || true
	done
	$B/bin/bash ./aggregate-results.sh test-results
	cd ..
	$M unit-tests || echo "build.sh: the unit tests failed"
	) > $W/check.log 2>&1 < /dev/null || true
	egrep "^(missing prereq:|failed test|fixed |success |failed |broken |total )|^build.sh:" \
		$W/check.log || true
	echo "files left in /tmp and /var/tmp:"
	find /tmp /var/tmp -user `id -un` -newer $W/tmp/marker -print 2> /dev/null || true
fi

rm -rf $S
$M install DESTDIR=$S > $W/install.log 2>&1 || { tail -30 $W/install.log; exit 1; }
cd $S$B
# the man pages of the release (generating them needs asciidoc and xmlto)
mkdir -p share/man
(cd share/man && gzip -dc $D/dl/git-manpages-$V.tar.gz | tar xf - && \
    rm -f man1/gitweb.1 man5/gitweb.conf.5)
mkdir -p src/brim_git
cp $D/dl/git-$V.tar.gz $D/dl/git-manpages-$V.tar.gz $K/git-$V-irix.patch \
    src/brim_git/
