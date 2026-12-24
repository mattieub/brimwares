#!/bin/sh
# build.sh: build GLib 2.90.3 for brim_glib with Meson (brim_meson), samu
# (brim_samurai) and gcc 4.7.4 (brim_gcc): Meson does not know MIPSpro.
# Against brim_libffi, brim_pcre2, brim_zlib, brim_gettext (libintl) and
# brim_libiconv; python3 of brim_python3 runs the build scripts; the
# rst2man of docutils (only to build) makes the man pages. Installs in
# stage/brim_glib.
set -e
V=2.90.3
DU=0.23.2
D=${BRIM:-$HOME/brimbelle}
# gcc (/var/tmp/cc*) and the tests write their temporary files in
# TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_glib
S=$D/stage/brim_glib
B=/usr/brimbelle
W=$D/build/glib
PATH=$W/bin:$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
PKG_CONFIG_PATH=$B/lib32/pkgconfig
export PATH PKG_CONFIG_PATH

rm -rf $W
mkdir -p $W/bin
cd $W
# docutils (pure Python): only its rst2man, which Meson looks for in PATH
gzip -dc $D/dl/docutils-$DU.tar.gz | tar xf -
cat > bin/rst2man <<EOF
#!$B/bin/python3
import sys
sys.path.insert(0, "$W/docutils-$DU")
from docutils.core import rst2man
rst2man()
EOF
chmod 755 bin/rst2man
xz -dc $D/dl/glib-$V.tar.xz | tar xf -
cd glib-$V
# The IRIX patch, in the library:
# - glib/gmain.c: g_get_monotonic_time() on CLOCK_SGI_CYCLE, the 64-bit
#   free-running counter (IRIX has no CLOCK_MONOTONIC); CLOCK_REALTIME
#   where the counter is smaller and wraps (as brim_python3);
# - glib/gthread-posix.c: GCond without pthread_condattr_setclock():
#   pthread_cond_timedwait() waits until now on CLOCK_REALTIME plus what
#   remains of the monotonic time ("#error Cannot support GCond"
#   otherwise);
# - glib/gthread.c: g_get_num_processors() with _SC_NPROC_ONLN;
# - gio/gsocket.c: the XPG5 struct msghdr, _xpg5_sendmsg() and
#   _xpg5_recvmsg() (the default one is that of 4.3BSD, with no ancillary
#   data nor flags; as brim_python3), and an empty SCM_RIGHTS item (an
#   empty GUnixFDMessage) left out of the message: the kernel of IRIX
#   6.5.30 panics on an SCM_RIGHTS item without a whole descriptor; a
#   GSocket made from a socket of socketpair() is AF_UNIX (IRIX gives it
#   no address, and has no SO_DOMAIN);
# - gio/gunixfdmessage.c, gsocket.c: SCM_RIGHTS, hidden without
#   _XOPEN_SOURCE;
# - gio/gunixmounts.c: /dev/root resolved before the getmntent() loops
#   take their lock: without getmntent_r() the lookup took the same lock
#   (a deadlock of g_volume_monitor_get(), gio info, GtkFileChooser...),
#   and its success path did not release it;
# - gobject/gclosure.c: the pointers that libffi returns (strings,
#   objects, boxed types) widened to ffi_arg, as the integers: on the
#   big-endian n32 ABI the marshaller read the high half (NULL);
# - glib/gutils.c, gio/xdgmime/xdgmime.c: /usr/brimbelle/share/ and
#   /usr/share/ as the default of XDG_DATA_DIRS, not /usr/local/share/
#   (GSettings, GIO and GTK find schemas, MIME types, icons, desktop
#   files in them);
# - glib/gstrfuncs.c: g_strerror() of an unknown error, for which the
#   strerror() of IRIX returns NULL;
# - glib/genviron.c: g_setenv() refuses an empty name (putenv() only);
# - glib/gfileutils.c: strnlen() where IRIX has none;
# - glib/glib-unix.c: g_unix_fd_query_path() is not supported;
# - glib/grefstring.c: the alignment of the header with gcc on IRIX;
# - gio/gmemorymonitorbase.c: no memory ratio from sysinfo(), which is
#   that of SVR4 on IRIX;
# - IRIX has no O_CLOEXEC nor O_NOFOLLOW: O_CLOEXEC is FD_CLOEXEC where it
#   only goes to g_unix_open_pipe(), which takes both (glib-unix.c,
#   gwakeup.c, gtester.c, gtestdbus.c, gfile.c, tests), and 0 in the
#   open() of grand.c (/dev/urandom) and gmemorymonitorpsi.c (Linux
#   only); O_NOFOLLOW is 0 in gtrashportal.c (Flatpak only);
# - gio/glib-compile-resources.c: xmllint without --nonet (the xmllint
#   of IRIX is libxml2 2.5.5);
# - glib/gmacros.h: no C++11 attributes with g++ 4.7; MIN and MAX spelled
#   as in <sys/param.h> (MIPSpro warned about the redefinition); a
#   fallback of g_macro__has_attribute(flag_enum) for gcc 4.7 (-Wundef);
#   glib/gstrfuncs.h: no pointer cast to an integer for MIPSpro.
# In the tests:
# - the tests that pass descriptors (SCM_RIGHTS) are left out: they can
#   panic the kernel (gdbus-peer, socket, unix-fd);
# - glib/tests/unix.c: sigaltstack() given the top of the stack, as IRIX
#   wants (the handler wrote in the heap below the block); no
#   g_unix_fd_query_path(); /bin/sleep 0 for child-wait (whole seconds);
# - glib/tests/logging.c: would-drop-robustness skipped: the
#   pthread_rwlock of IRIX prefers writers, and its two writer threads
#   kept the lock from the reader that stops them (busy for ever);
# - gobject/tests/reference.c: /object/weak-ref/concurrent/1 skipped on
#   one processor: each thread must see the race a number of times, and
#   did not in 10 minutes on the M:N threads of IRIX (busy, no deadlock);
# - glib/tests/utils.c: realpath() with a buffer; glib/tests/mapping.c:
#   the handler of SIGUSR1 set again (signal() of System V);
# - gio/tests/iptosmessage.c: no IP_RECVTOS nor IPV6_TCLASS on IRIX;
# - glib/tests/meson.build: _SGI_SOURCE in the tests of the strict C
#   standards (isnan(), realpath()); _Exit, F_DUPFD_CLOEXEC, typeof and
#   void * casts in C++, %p of objects-refcount1.
patch -p1 -s < $K/glib-$V-irix.patch
if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (glib is threaded: the errno of the thread).
# CXXFLAGS: Meson looks for libraries (intl) with the C++ compiler when
#   the project has one (glib checks its headers with g++).
# -I$B/include: the libintl.h of brim_gettext, and the iconv.h of GNU
#   libiconv, which renames iconv_open (the IRIX iconv in libc would be
#   taken otherwise, and it lacks most character sets).
# -L$B/lib32 and the run path: ld32 looks for the libraries that the
#   shared libraries of the link need in the -L directories, and the
#   test programs of the setup must find them when they run.
# -Dc_std=gnu11: with -std=c11 gcc does not define _SGI_SOURCE, and the
#   headers of IRIX hide what is beside POSIX.
# -Doptimization=2: the release buildtype would be -O3.
# -Dglib_debug=disabled: no G_ENABLE_DEBUG (the choice of distributions).
# -Dbsymbolic_functions=false: ld32 ignores -Bsymbolic-functions.
# -Dxattr=false: IRIX has attr_get(), not getxattr().
# -Dlibelf=disabled: only for gresource, to read resources in ELF files.
# --wrap-mode=nodownload: the libraries of brimbelle, and the gvdb of the
#   archive; nothing is downloaded.
F="-mabi=n32 -mips4 -mtune=r12000 -D_SGI_MP_SOURCE -I$B/include"
CC=gcc CXX=g++ CFLAGS="$F" CXXFLAGS="$F" \
LDFLAGS="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
meson setup --prefix=$B --libdir=lib32 --sysconfdir=etc --localstatedir=var \
	--mandir=share/man --wrap-mode=nodownload -Dc_std=gnu11 -Doptimization=2 \
	-Ddebug=false -Db_colorout=never -Ddefault_library=both \
	-Dglib_debug=disabled -Dman-pages=enabled -Ddocumentation=false \
	-Dintrospection=disabled -Dselinux=disabled -Dxattr=false \
	-Dlibmount=disabled -Ddtrace=disabled -Dsystemtap=disabled \
	-Dsysprof=disabled -Dlibelf=disabled -Dbsymbolic_functions=false \
	-Dnls=enabled -Dtests=true -Dinstalled_tests=false \
	_build > $W/setup.log 2>&1 || { tail -30 $W/setup.log >&2; exit 1; }
egrep "Run-time dependency|Program (python3|rst2man)|Checking for function \"(clock_gettime|pthread_condattr_setclock|posix_memalign|poll)\"|C99 (v)?snprintf|Unix98 printf|lock free|file_monitor" $W/setup.log || true
# the atomic operations: the __sync builtins of gcc, lock-free (else a
# global mutex in every g_atomic_* call)
grep "define G_ATOMIC_LOCK_FREE" _build/glib/glibconfig.h ||
	{ echo "build.sh: no lock-free atomic operations" >&2; exit 1; }
meson compile -C _build > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `grep -c 'warning:' $W/make.log`"
# GNU libiconv and libintl in libglib
for l in libiconv.so.3 libintl.so.9; do
	elfdump -Dl _build/glib/libglib-2.0.so.0 | grep $l > /dev/null ||
		{ echo "build.sh: libglib-2.0 without $l" >&2; exit 1; }
done

# the tests, one at a time (some time themselves), with 5 times the
# timeouts of the project, an Octane being slow (gvariant,
# closure-refcount, mkenums.py...), and 20 times for the slowest,
# unicode-normalize (4 min to normalize 700 MB in its overflow test).
# The descriptors up to the hard limit: one GWakeup is two pipes on IRIX
# (no eventfd), and the 200 of the soft limit are too few for the
# mainloop test; poll-fdset wants one above 1056.
# stream-rw_all is left out: poll() on IRIX says POLLOUT for a pipe as
# soon as it has room for one byte, but a write of PIPE_BUF bytes or less
# is atomic and fails with EAGAIN when it does not fit; the test fills a
# pipe 100 bytes at a time, and GUnixOutputStream retries for ever (with
# a reader it only spins until the reader makes room).
ulimit -n `ulimit -H -n`
SLOW=glib:unicode-normalize
T=`meson test -C _build --list 2>/dev/null | sed 's/.* - //' |
	egrep -v ':(stream-rw_all|unicode-normalize)$'`
meson test -C _build --num-processes 1 --timeout-multiplier 5 $T > $W/check.log 2>&1 || true
cp _build/meson-logs/testlog.txt $W/testlog.txt
meson test -C _build --num-processes 1 --timeout-multiplier 20 $SLOW > $W/check-slow.log 2>&1 || true
cp _build/meson-logs/testlog.txt $W/testlog-slow.txt
egrep "^(Ok|Expected Fail|Fail|Unexpected Pass|Skipped|Timeout):" $W/check.log $W/check-slow.log || true
# the failures that IRIX explains (see the relnotes); any other one stops
KNOWN="collate date fileutils gdatetime spawn-test appmonitor
testfilemonitor gsettings g-file-info gdbus-peer gdbus-address-get-session"
bad=
for t in `cat $W/check.log $W/check-slow.log | egrep "^ *[0-9]+/[0-9]+ " |
	egrep -v " (OK|SKIP|EXPECTEDFAIL) " | sed 's/.* - glib:\([^ ]*\) .*/\1/'`; do
	case " `echo $KNOWN` " in
	*" $t "*) echo "known failure: $t" ;;
	*) bad="$bad $t" ;;
	esac
done
if [ -n "$bad" ]; then echo "build.sh: tests failed:$bad" >&2; exit 1; fi

rm -rf $S
meson install -C _build --destdir $S > $W/install.log 2>&1 ||
	{ tail -30 $W/install.log >&2; exit 1; }
cd $S$B
# no gdb, valgrind nor bash-completion in brimbelle
rm -rf share/gdb share/glib-2.0/gdb share/glib-2.0/valgrind share/bash-completion
# the Python scripts (gdbus-codegen, glib-genmarshal, glib-mkenums,
# gtester-report) run with the python3 of brim_python3, whatever PATH is
for f in `grep -l '^#!/usr/bin/env python3$' bin/* || true`; do
	perl -pi -e "s~^#!/usr/bin/env python3\$~#!$B/bin/python3~ if \$. == 1" $f
	sed -n 1p $f
done
file lib32/lib*-2.0.so.0.* bin/gio
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in lib32/lib*-2.0.so.0.* bin/* libexec/*; do
	r=`elfdump -L $f 2> /dev/null | egrep RPATH || true`
	case "$r" in
	*build*) echo "build.sh: $f: $r" >&2; exit 1 ;;
	esac
done
for f in lib32/lib*-2.0.so.0.*; do
	echo "$f:" `elfdump -L $f | egrep 'SONAME|NEEDED|RPATH' | awk '{print $3}'`
done

# the staged programs on the staged libraries: _RLDN32_ROOT puts the
# stage before the run path (/usr/brimbelle/lib32; it goes before
# LD_LIBRARYN32_PATH, and gio said nothing and returned 1 with the
# libraries in _RLDN32_LIST). GIO on a file,
# the volume monitor on /etc/mtab (the getmntent() of IRIX), GSettings,
# a Python script
(
_RLDN32_ROOT=$S:/
GSETTINGS_BACKEND=memory
export _RLDN32_ROOT GSETTINGS_BACKEND
cd $S$B/bin
./gio info -a standard::size,standard::content-type,unix::mode /etc/passwd
./gio mount -l | sed -n 1,3p
./gsettings list-schemas | wc -l
./glib-mkenums --version
)
# the ABI between MIPSpro and gcc: GTK and the X programs of brimbelle
# built with MIPSpro call this glib built with gcc (varargs with doubles
# and 64-bit integers, threads and GCond, iconv, GObject, GIO)
cat > $W/abi.c <<'EOC'
/* abi.c: a MIPSpro program on brim_glib */
#include <stdio.h>
#include <string.h>
#include <glib.h>
#include <glib-object.h>
#include <gio/gio.h>

static GMutex m;
static GCond c;
static int flag;

static gpointer
worker (gpointer data)
{
	g_usleep (100000);
	g_mutex_lock (&m);
	flag = 1;
	g_cond_signal (&c);
	g_mutex_unlock (&m);
	return data;
}

static void
notified (GObject *o, GParamSpec *p, gpointer data)
{
	(*(int *) data)++;
}

int
main (void)
{
	int bad = 0, n = 0;
	char *s;
	gint64 t0, t1, end;
	gboolean got;
	GThread *th;
	gsize w;
	GError *e = NULL;
	GObject *o, *src, *got_src = NULL;
	GFile *f;
	char *text = NULL;

	s = g_strdup_printf ("%g %s %d %.3f %" G_GINT64_FORMAT, 2.5, "x", 3, 1.0 / 3, (gint64) 1 << 40);
	if (strcmp (s, "2.5 x 3 0.333 1099511627776") != 0)
		bad |= 1;
	printf ("printf: %s\n", s);
	g_free (s);

	t0 = g_get_monotonic_time ();
	g_usleep (50000);
	t1 = g_get_monotonic_time ();
	if (t1 - t0 < 45000 || t1 - t0 > 1000000)
		bad |= 2;
	printf ("monotonic: %ld us for 50000, %u processors\n", (long) (t1 - t0), g_get_num_processors ());

	g_mutex_lock (&m);
	end = g_get_monotonic_time () + 200000;
	got = g_cond_wait_until (&c, &m, end);
	t1 = g_get_monotonic_time ();
	if (got || t1 < end || t1 - end > 500000)
		bad |= 4;
	printf ("cond timeout: %ld us late\n", (long) (t1 - end));
	th = g_thread_new ("w", worker, NULL);
	end = g_get_monotonic_time () + 5 * G_TIME_SPAN_SECOND;
	while (!flag)
		if (!g_cond_wait_until (&c, &m, end))
			break;
	g_mutex_unlock (&m);
	g_thread_join (th);
	if (!flag)
		bad |= 8;

	s = g_convert ("\xe9t\xe9 \xa4", -1, "UTF-8", "ISO-8859-15", NULL, &w, &e);
	if (s == NULL || strcmp (s, "\xc3\xa9t\xc3\xa9 \xe2\x82\xac") != 0)
		bad |= 16;
	printf ("iconv: %s (%s)\n", s ? s : "(null)", e ? e->message : "ok");
	if (s && (g_utf8_strlen (s, -1) != 5 || !g_utf8_validate (s, -1, NULL)))
		bad |= 32;
	g_free (s);

	o = g_object_new (G_TYPE_BINDING_GROUP, NULL);
	src = g_object_new (G_TYPE_OBJECT, NULL);
	g_signal_connect (o, "notify::source", G_CALLBACK (notified), &n);
	g_object_set (o, "source", src, NULL);
	g_object_get (o, "source", &got_src, NULL);
	if (n != 1 || got_src != src)
		bad |= 64;
	if (got_src)
		g_object_unref (got_src);
	g_object_set (o, "source", NULL, NULL);
	g_object_unref (o);
	g_object_unref (src);

	f = g_file_new_for_path ("/etc/passwd");
	if (!g_file_load_contents (f, NULL, &text, &w, NULL, &e) || strncmp (text, "root:", 5) != 0)
		bad |= 128;
	printf ("gio: %lu bytes\n", (unsigned long) w);
	g_free (text);
	g_object_unref (f);

	if (bad)
		printf ("abi: FAILED (%d)\n", bad);
	else
		printf ("abi: ok\n");
	return bad;
}
EOC
/usr/bin/c99 -n32 -mips4 -O2 -diag_error 1035,1196 -D_SGI_MP_SOURCE \
	-I$S$B/include/glib-2.0 -I$S$B/lib32/glib-2.0/include -o $W/abi $W/abi.c \
	-L$S$B/lib32 -L$B/lib32 -lgio-2.0 -lgobject-2.0 -lglib-2.0
_RLDN32_ROOT=$S:/ $W/abi || { echo "build.sh: the ABI test failed" >&2; exit 1; }

mkdir -p src/brim_glib
cp $D/dl/glib-$V.tar.xz $K/glib-$V-irix.patch src/brim_glib/
find . \( -type f -o -type l \) -print | sort | egrep -v '/(include|locale)/'
echo "`find include -type f -print | wc -l` headers, `ls share/locale | wc -l` languages in share/locale"
