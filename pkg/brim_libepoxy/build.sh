#!/bin/sh
# build.sh: build libepoxy 1.5.10 (the OpenGL function pointer manager
# of GTK) for brim_libepoxy with Meson (brim_meson), samu (brim_samurai)
# and gcc 4.7.4 (brim_gcc): Meson does not know MIPSpro. GLX only, on
# the libGL of IRIX. Install it in stage/brim_libepoxy, check it, then
# run its tests (on the X server when DISPLAY is set).
set -e
V=1.5.10
D=${BRIM:-$HOME/brimbelle}
# the compilers and the tests write their temporary files in TMPDIR:
# keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libepoxy
S=$D/stage/brim_libepoxy
B=/usr/brimbelle
W=$D/build/libepoxy
PATH=$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/libepoxy-$V.tar.xz | tar xf -
cd libepoxy-$V
# The IRIX patch: meson.build takes the libGL of IRIX, which has no
# gl.pc, for the test that links with it, and leaves out the test linked
# with -z now, which the ld32 of IRIX has not; src/dispatch_common.c opens the libGL of IRIX by its
# name, libGL.so (libGL.so.1 elsewhere); the dlopen() of IRIX has no
# RTLD_NOLOAD, with which epoxy asks whether a library is loaded already:
# it is loaded then (libGL; EGL and GLES are not in IRIX); IRIX has no
# err.h, of which it uses nothing. src/dispatch_glx.c: the libGL of IRIX
# has glXGetProcAddressARB but does not name GLX_ARB_get_proc_address in
# its GLX extensions, which epoxy needs to call it: the extension is
# there when the function is. test/err.h: the errx() of BSD for the
# tests. test/glx_beginend.c calls glMultiTexCoord*, of GL 1.3 or
# GL_ARB_multitexture, inside glBegin/glEnd, where epoxy takes it as
# present; the GL of IRIX (1.2 on VPro) may have neither: the test calls
# it only if the GL has it.
patch -p1 -s < $K/libepoxy-$V-irix.patch
if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library.
# -Doptimization=2: the release buildtype would be -O3.
# -Ddefault_library=shared: the definitions of EPOXY_PUBLIC are made for
#   a shared library only (as the distributions build it).
# -Dglx=yes -Degl=no: IRIX has GLX (1.3) and no EGL.
# The dispatch tables are generated from the registry of Khronos in the
# archive by src/gen_dispatch.py (brim_python3).
F="-mabi=n32 -mips4 -mtune=r12000 -D_SGI_MP_SOURCE"
CC=gcc CFLAGS="$F" LDFLAGS="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
meson setup --prefix=$B --libdir=lib32 --wrap-mode=nodownload \
	-Doptimization=2 -Ddebug=false -Db_colorout=never -Ddefault_library=shared \
	-Dglx=yes -Degl=no -Dx11=true -Ddocs=false -Dtests=true \
	_build > $W/setup.log 2>&1 || { tail -30 $W/setup.log >&2; exit 1; }
egrep "Run-time dependency|Library (dl|GL)|Program python|Checking for function" $W/setup.log || true
meson compile -C _build > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `grep -c 'warning:' $W/make.log || true`"

rm -rf $S
meson install -C _build --destdir $S > $W/install.log 2>&1 ||
	{ tail -30 $W/install.log >&2; exit 1; }
cd $S$B
file lib32/libepoxy.so.*.*
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in lib32/libepoxy.so.*.*; do
	echo "$f:" `elfdump -L $f | egrep 'SONAME|NEEDED|RPATH' | awk '{print $3}'`
	case "`elfdump -L $f | egrep RPATH || true`" in
	*build*|*stage*|*overlay*) echo "build.sh: $f: bad run path" >&2; exit 1 ;;
	esac
done
for f in `find . -type f -print`; do
	# (/usr/bin/strings, that of IRIX: the strings of the data of a
	# binary. meson install shortens the run path of the build in place
	# in .dynstr, where the rest of it stays, referenced by no entry;
	# the run path itself is checked above. ld32 records its command
	# line, -L paths included, in each binary: not a dependency, mkdist
	# skips it too)
	if /usr/bin/strings $f | egrep -v "^ld32::" | egrep "/usr/(local|nekoware)|$D/" > $W/paths.txt; then
		echo "build.sh: $f:" >&2; sort -u $W/paths.txt | sed 5q >&2; exit 1
	fi
done
strings lib32/libepoxy.so.*.* | egrep '^lib(GL|EGL|GLES)' | sort -u | tr '\n' ' '; echo
sed -n '/^Requires/p;/^Libs/p;/^Cflags/p;/^epoxy_has/p' lib32/pkgconfig/epoxy.pc
# a program built by MIPSpro on the staged library built by gcc, in a
# GLX context (in a window never mapped): a core function with float
# arguments and an extension function (found by glXGetProcAddressARB)
# through epoxy, read back from the GL
if [ -n "$DISPLAY" ]; then
	cat > $W/abi.c <<'EOC'
#include <stdio.h>
#include <math.h>
#include <epoxy/gl.h>
#include <epoxy/glx.h>

static int
near4 (const GLfloat *v, float a, float b, float c, float d)
{
	return fabs (v[0] - a) < 0.02 && fabs (v[1] - b) < 0.02 &&
	       fabs (v[2] - c) < 0.02 && fabs (v[3] - d) < 0.02;
}

int
main (void)
{
	Display *dpy;
	XVisualInfo *vi;
	XSetWindowAttributes swa;
	Window win;
	GLXContext ctx;
	int attr[] = { GLX_RGBA, GLX_RED_SIZE, 1, GLX_GREEN_SIZE, 1,
		GLX_BLUE_SIZE, 1, None };
	GLfloat c[4], b[4];
	int bad = 0, has_bc;

	dpy = XOpenDisplay (NULL);
	if (dpy == NULL || !epoxy_has_glx (dpy)) {
		printf ("no display or no GLX\n");
		return 1;
	}
	vi = glXChooseVisual (dpy, DefaultScreen (dpy), attr);
	if (vi == NULL) {
		printf ("no RGBA visual\n");
		return 1;
	}
	swa.colormap = XCreateColormap (dpy, RootWindow (dpy, vi->screen),
		vi->visual, AllocNone);
	swa.border_pixel = 0;
	win = XCreateWindow (dpy, RootWindow (dpy, vi->screen), 0, 0, 16, 16,
		0, vi->depth, InputOutput, vi->visual, CWColormap | CWBorderPixel,
		&swa);
	ctx = glXCreateContext (dpy, vi, NULL, True);
	if (ctx == NULL || !glXMakeCurrent (dpy, win, ctx)) {
		printf ("no GLX context\n");
		return 1;
	}
	/* a core function with float arguments */
	glClearColor (0.25f, 0.5f, 0.75f, 1.0f);
	glGetFloatv (GL_COLOR_CLEAR_VALUE, c);
	if (!near4 (c, 0.25f, 0.5f, 0.75f, 1.0f))
		bad |= 1;
	/* an extension function, found by glXGetProcAddressARB */
	has_bc = epoxy_has_gl_extension ("GL_EXT_blend_color");
	if (has_bc) {
		glBlendColorEXT (0.125f, 0.25f, 0.5f, 0.75f);
		glGetFloatv (GL_BLEND_COLOR_EXT, b);
		if (!near4 (b, 0.125f, 0.25f, 0.5f, 0.75f))
			bad |= 2;
	}
	if (epoxy_has_gl_extension ("GL_EXT_no_such_extension"))
		bad |= 4;
	if (glGetError () != GL_NO_ERROR)
		bad |= 8;
	printf ("GL %d, GLX %d, %s, clear color %.3g %.3g %.3g %.3g, "
		"GL_EXT_blend_color %d\n", epoxy_gl_version (),
		epoxy_glx_version (dpy, vi->screen),
		(const char *) glGetString (GL_RENDERER),
		c[0], c[1], c[2], c[3], has_bc);
	glXMakeCurrent (dpy, None, NULL);
	glXDestroyContext (dpy, ctx);
	XDestroyWindow (dpy, win);
	XCloseDisplay (dpy);
	printf ("libepoxy 1.5.10: %s\n", bad ? "FAILED" : "ok");
	return bad;
}
EOC
	c99 -n32 -mips4 -O2 -I$S$B/include -o $W/abi $W/abi.c \
		-L$S$B/lib32 -lepoxy -lX11 -rpath $B/lib32
	_RLDN32_ROOT=$S:/ $W/abi || { echo "build.sh: the ABI test failed" >&2; exit 1; }
else
	echo "no DISPLAY: no ABI test"
fi

# the tests: the headers and the types, then those of GLX (they create a
# GLX context in a window that is never mapped) when DISPLAY is set
cd $W/libepoxy-$V
if [ -n "$DISPLAY" ]; then
	T=
else
	T=`meson test -C _build --list 2>/dev/null | sed 's/.* - //' | egrep -v 'glx'`
fi
meson test -C _build --num-processes 1 --timeout-multiplier 5 $T > $W/check.log 2>&1 || true
cp _build/meson-logs/testlog.txt $W/testlog.txt
egrep "^ *[0-9]+/[0-9]+ |^(Ok|Expected Fail|Fail|Unexpected Pass|Skipped|Timeout):" $W/check.log || true
bad=`egrep "^ *[0-9]+/[0-9]+ .* (FAIL|TIMEOUT|ERROR)" $W/check.log || true`
if [ -n "$bad" ]; then echo "build.sh: tests failed:" >&2; echo "$bad" >&2; exit 1; fi

cd $S$B
mkdir -p src/brim_libepoxy
cp $D/dl/libepoxy-$V.tar.xz $K/libepoxy-$V-irix.patch src/brim_libepoxy/
find . \( -type f -o -type l \) -print | sort | egrep -v '/include/'
echo "`find include -type f -print | wc -l` headers"
