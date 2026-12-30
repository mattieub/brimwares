#!/bin/sh
# build.sh: install mypaint-brushes 1.3.1 (the brushes of MyPaint for
# libmypaint 1.x, "mypaint-brushes-1.0": GIMP 2.10 lists them as its
# MyPaint brushes) in stage/brim_mypaint_brushes. Checks that every brush
# is JSON (brim_python3) and has its preview. Nothing to compile.
set -e
V=1.3.1
D=${BRIM:-$HOME/brimbelle}
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_mypaint_brushes
S=$D/stage/brim_mypaint_brushes
B=/usr/brimbelle
W=$D/build/mypaint_brushes
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W $S
mkdir -p $W
cd $W
xz -dc $D/dl/mypaint-brushes-$V.tar.xz | tar xf -
cd mypaint-brushes-$V
bash ./configure --prefix=$B > $W/configure.log 2>&1 || { tail -20 $W/configure.log >&2; exit 1; }
gmake > $W/make.log 2>&1 || { tail -20 $W/make.log >&2; exit 1; }
gmake install DESTDIR=$S > $W/install.log 2>&1 || { tail -20 $W/install.log >&2; exit 1; }
mkdir -p $S$B/share/doc/brim_mypaint_brushes
cp COPYING README AUTHORS $S$B/share/doc/brim_mypaint_brushes/

cd $S$B/share/mypaint-data/1.0/brushes
# a parenthesis begins an attribute in an idb file of IRIX (gendist):
# smudge_ink(0.7)_sm of kaerhon_v1 becomes smudge_ink_0.7_sm (its two
# files and its line of order.conf)
for e in .myb _prev.png; do
	mv "kaerhon_v1/smudge_ink(0.7)_sm$e" kaerhon_v1/smudge_ink_0.7_sm$e
done
sed "s|^kaerhon_v1/smudge_ink(0\.7)_sm\$|kaerhon_v1/smudge_ink_0.7_sm|" order.conf > $W/order.conf
cat $W/order.conf > order.conf
if find . -name "*[()]*" -print | grep . ; then echo "build.sh: a parenthesis in a name" >&2; exit 1; fi
egrep "smudge_ink" order.conf
n=`find . -name '*.myb' -print | wc -l`
echo "brushes: $n, previews: `find . -name '*_prev.png' -print | wc -l`"
for f in `find . -name '*.myb' -print`; do
	[ -f `echo $f | sed 's/\.myb$/_prev.png/'` ] ||
		{ echo "build.sh: $f: no preview" >&2; exit 1; }
done
# every brush is JSON (libmypaint reads them with json-c), with a
# version and its settings
find . -name '*.myb' -print | sort > $W/myb.list
$B/bin/python3 -I -c '
import json, sys
bad = 0
for f in open(sys.argv[1]).read().split():
    try:
        b = json.load(open(f, encoding="utf-8"))
        if "version" not in b or "settings" not in b:
            raise ValueError("no version or settings")
    except Exception as e:
        print("%s: %s" % (f, e)); bad += 1
print("JSON brushes: %d, bad: %d" % (len(open(sys.argv[1]).read().split()), bad))
sys.exit(1 if bad else 0)' $W/myb.list || { echo "build.sh: bad brushes" >&2; exit 1; }
for d in `ls`; do [ -d $d ] && echo "$d: `ls $d | egrep -c '\.myb$'`"; done
sed 5q order.conf

cd $S$B
cat share/pkgconfig/mypaint-brushes-1.0.pc
# no path of /usr/local, Nekoware or the build in the files
if find . -type f -print | xargs egrep -l "/usr/(local|nekoware)|$D/" > $W/paths.txt; then
	echo "build.sh: paths in:" >&2; cat $W/paths.txt >&2; exit 1
fi
mkdir -p src/brim_mypaint_brushes
cp $D/dl/mypaint-brushes-$V.tar.xz src/brim_mypaint_brushes/
cd $S
find . -type f -print | egrep -v '\.(myb|png)$' | sort
echo "`find . -type f -print | wc -l` files"
du -sk .
