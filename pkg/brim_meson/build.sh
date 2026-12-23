#!/bin/sh
# build.sh: install meson 1.13.0 (pure Python) for brim_meson with the
# python3 of brim_python3, and the IRIX patch, in stage/brim_meson.
# Nothing is compiled: mesonbuild is copied into site-packages, compiled
# to .pyc (checked-hash: they stay valid whatever times inst gives the
# .py files), and run by /usr/brimbelle/bin/meson.
# CHECK=1 also runs a selection of the project tests of meson (TESTS
# below, C and C++ with gcc of brim_gcc, samu of brim_samurai) from the
# patched source tree: build/meson/check.log.
set -e
V=1.13.0
PY=3.15
D=${BRIM:-$HOME/brimbelle}
# gcc (/var/tmp/cc*) and the tests write their temporary files in TMPDIR:
# keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_meson
S=$D/stage/brim_meson
B=/usr/brimbelle
W=$D/build/meson
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/meson-$V.tar.gz | tar xf -
cd meson-$V
patch -p1 -s < $K/meson-$V-irix.patch
find . -name '*.orig' -print | xargs rm -f
$B/bin/python3 meson.py --version

rm -rf $S
SP=$S$B/lib/python$PY/site-packages
mkdir -p $SP $S$B/bin $S$B/share/man/man1 $S$B/share/zsh/site-functions
tar cf - mesonbuild | (cd $SP && tar xf -)
find $SP -name __pycache__ -print | xargs rm -rf
$B/bin/python3 -m compileall -q --invalidation-mode checked-hash \
	-s $S -p / $SP/mesonbuild
# the metadata pip and importlib.metadata read (no RECORD: inst, not
# pip, removes meson)
DI=$SP/meson-$V.dist-info
mkdir -p $DI
cp PKG-INFO $DI/METADATA
echo brimbelle > $DI/INSTALLER
echo mesonbuild > $DI/top_level.txt
printf '[console_scripts]\nmeson = mesonbuild.mesonmain:main\n' > $DI/entry_points.txt
# the console script of setup.cfg
cat > $S$B/bin/meson <<END
#!$B/bin/python3
# meson $V (brim_meson): mesonbuild is in $B/lib/python$PY/site-packages
import sys
from mesonbuild.mesonmain import main
sys.exit(main())
END
chmod 755 $S$B/bin/meson
cp man/meson.1 $S$B/share/man/man1/
cp data/shell-completions/zsh/_meson $S$B/share/zsh/site-functions/
# the installed meson runs from the stage
PYTHONPATH=$SP $B/bin/python3 $S$B/bin/meson --version

if [ -n "$CHECK" ]; then
	# C and C++ (g++ 4.7: C++11 at most); categories common and platform-linux (linuxlike)
	# (pkg-config, rpaths, library versions). gcc first in PATH.
	TESTS='common/1 trivial|common/2 cpp|common/3 static|common/4 shared|common/5 linkstatic|common/6 linkshared|common/14 configure file|common/24 library versions|common/28 try compile|common/30 sizeof|common/32 has header|common/36 has function|common/38 alignment|common/39 library chain|common/41 test args|common/42 subproject|common/44 pkgconfig-gen|common/49 custom target|common/53 install script|common/55 exe static shared|common/94 threads|common/117 shared module|common/137 whole archive|common/145 recursive linking|common/148 shared module resolving symbol in executable|common/178 bothlibraries|common/194 static threads|common/197 function attributes|common/221 zlib|common/249 install_symlink|common/281 pkgconfig-gen|common/288 atomic|platform-linux/1 pkg-config|platform-linux/6 subdir include order|platform-linux/7 library versions|platform-linux/8 subproject library install|platform-linux/10 large file support|platform-linux/11 runpath rpath ldlibrarypath|platform-linux/14 static dynamic linkage'
	IFS='|'
	set -- $TESTS
	unset IFS
	(PATH=$B/gcc-4.7/bin:$PATH CC=gcc CXX=g++ \
	    $B/bin/python3 run_project_tests.py --only "$@") > $W/check.log 2>&1 || true
	egrep "^(Total|Passed|Failed|Skipped)|FAIL|Failed test" $W/check.log | head -60 || true
fi

# the run paths of IRIX: a chain of libraries of the build and older ones
# of the same soname in a run path of LDFLAGS
if [ -n "$CHECK" ]; then sh $K/check-rpath.sh; fi

mkdir -p $S$B/src/brim_meson
cp $D/dl/meson-$V.tar.gz $K/meson-$V-irix.patch $S$B/src/brim_meson/
