#!/bin/sh
# check-rpath.sh: the libraries of the build and the installed ones of
# the same soname, on IRIX, with the meson of the stage of brim_meson.
# rld looks in DT_RPATH before LD_LIBRARY_PATH, and ld32 puts the
# DT_RPATH of the DSOs given at the link first. A chain: prog links
# libbar.so.1, which links libfoo.so.1, which links an "installed"
# libext.so.1 whose run path is OLD (as /usr/brimbelle/lib32 is the run
# path of the libraries of brimbelle); LDFLAGS gives OLD too, and OLD has
# older libfoo.so.1 and libbar.so.1 (foo() returns 1, bar() 41: prog
# fails with them). meson test and the program run alone must pass
# (scripts/irixlink.py of the patch); then meson install: the libraries and the program have OLD in their run path and
# no path of the build directory.
D=${BRIM:-$HOME/brimbelle}
S=$D/stage/brim_meson
B=/usr/brimbelle
SP=$S$B/lib/python3.15/site-packages
T=$D/build/meson/rpathtest
PATH=$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
rm -rf $T
mkdir -p $T/old $T/src
cd $T/old
echo 'int ext(void) { return 1; }' > ext.c
echo 'int foo(void) { return 1; }' > foo.c
echo 'int bar(void) { return 41; }' > bar.c
gcc -mabi=n32 -shared -o libext.so.1 -Wl,-soname,libext.so.1 -Wl,-rpath,$T/old ext.c
ln -s libext.so.1 libext.so
gcc -mabi=n32 -shared -o libfoo.so.1 -Wl,-soname,libfoo.so.1 foo.c
gcc -mabi=n32 -shared -o libbar.so.1 -Wl,-soname,libbar.so.1 bar.c
cd $T/src
printf 'int ext(void);\nint foo(void) { return ext() + 1; }\n' > foo.c
printf 'int foo(void);\nint bar(void) { return foo() + 40; }\n' > bar.c
printf 'int bar(void);\nint foo(void);\nint main(void) { return bar() == 42 && foo() == 2 ? 0 : 1; }\n' > prog.c
cat > meson.build <<EOM
project('irixrpath', 'c')
ext = meson.get_compiler('c').find_library('ext', dirs: '$T/old')
foo = shared_library('foo', 'foo.c', version: '1.0.0', soversion: '1', dependencies: ext, install: true)
bar = shared_library('bar', 'bar.c', version: '1.0.0', soversion: '1', link_with: foo, install: true)
prog = executable('prog', 'prog.c', link_with: [bar, foo], install: true)
test('prog', prog)
EOM
meson() { PYTHONPATH=$SP $B/bin/python3 $S$B/bin/meson "$@"; }
bad=0
CC=gcc LDFLAGS="-mabi=n32 -Wl,-rpath,$T/old" CFLAGS=-mabi=n32 \
	meson setup --prefix=$T/inst _build > $T/setup.log 2>&1 &&
meson compile -C _build > $T/compile.log 2>&1 || { echo "check-rpath: build failed"; tail -20 $T/*.log; exit 1; }
if meson test -C _build > $T/test.log 2>&1; then echo "check-rpath: meson test: ok"
else echo "check-rpath: meson test: FAILED (old libraries loaded)"; bad=1; fi
if _build/prog; then echo "check-rpath: _build/prog alone: ok"
else echo "check-rpath: _build/prog alone: FAILED (old libraries loaded)"; bad=1; fi
for f in libfoo.so.1.0.0 libbar.so.1.0.0 prog; do
	echo "  build   $f: `elfdump -L _build/$f | egrep RPATH | sed 's/.*RPATH *//'`"
done
meson install -C _build --destdir $T/stage > $T/install.log 2>&1 || { echo "check-rpath: install failed"; tail -20 $T/install.log; exit 1; }
for f in lib32/libfoo.so.1.0.0 lib32/libbar.so.1.0.0 bin/prog; do
	r=`elfdump -L $T/stage$T/inst/$f | egrep RPATH | sed 's/.*RPATH *//'`
	echo "  install $f: $r"
	case ":$r:" in *_build*) echo "check-rpath: $f: a path of the build"; bad=1 ;; esac
	case ":$r:" in *":$T/old:"*) ;; *) echo "check-rpath: $f: no $T/old"; bad=1 ;; esac
done
[ $bad = 0 ] && echo "check-rpath: ok"
exit $bad
