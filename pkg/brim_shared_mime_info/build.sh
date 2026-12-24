#!/bin/sh
# build.sh: build shared-mime-info 2.5.1 (the MIME types database of
# freedesktop.org and update-mime-database) for brim_shared_mime_info,
# with Meson (brim_meson), samu (brim_samurai) and gcc 4.7.4 (brim_gcc):
# Meson does not know MIPSpro. Install it in stage/brim_shared_mime_info,
# build the database of the stage and check it with the gio of brim_glib.
set -e
V=2.5.1
D=${BRIM:-$HOME/brimbelle}
# the compilers write their temporary files in TMPDIR: keep them out of
# /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_shared_mime_info
S=$D/stage/brim_shared_mime_info
B=/usr/brimbelle
W=$D/build/shared-mime-info
PATH=$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

rm -rf $W
mkdir -p $W
cd $W
bzip2 -dc $D/dl/shared-mime-info-$V.tar.bz2 | tar xf -
cd shared-mime-info-$V
# The IRIX patch: update-mime-database is C++17 for std::filesystem only,
# which the g++ 4.7 of IRIX has not: the directories are read with GDir
# and tested with g_file_test (GLib) instead, and it is built as C++11
# (meson.build: cpp_std, no -lstdc++fs). Without XDG_DATA_DIRS, it takes
# that of the GLib of brimbelle, /usr/brimbelle/share/:/usr/share/ (not
# /usr/local/share), to tell whether the database is in the search path.
patch -p1 -s < $K/shared-mime-info-$V-irix.patch
if find . -name '*.rej' -print | grep . ; then echo "rejected hunks" >&2; exit 1; fi

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   program (update-mime-database is C++: CXXFLAGS too).
# -Doptimization=2: the release buildtype would be -O3.
# -Dupdate-mimedb=false: the database is built at the installation
#   (an exit operation of inst), not in the stage.
# -Dbuild-tests=false: the tests need xdgmime as a subproject, which
#   Meson would download (--wrap-mode=nodownload); the database is checked
#   below with the xdgmime of glib instead (gio info), which GTK uses.
# -Dbuild-spec=false: the specification needs xmlto.
# The translations of the descriptions are put into freedesktop.org.xml
#   by msgfmt (brim_gettext).
F="-mabi=n32 -mips4 -mtune=r12000 -D_SGI_MP_SOURCE -I$B/include"
CC=gcc CXX=g++ CFLAGS="$F" CXXFLAGS="$F" LDFLAGS="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
meson setup --prefix=$B --libdir=lib32 --wrap-mode=nodownload \
	-Doptimization=2 -Ddebug=false -Db_colorout=never \
	-Dupdate-mimedb=false -Dbuild-tests=false -Dbuild-spec=false \
	-Dbuild-translations=true -Dbuild-tools=true \
	_build > $W/setup.log 2>&1 || { tail -30 $W/setup.log >&2; exit 1; }
egrep "Run-time dependency|Program (xmllint|xmlto|msgfmt|itstool)" $W/setup.log || true
meson compile -C _build > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `grep -c 'warning:' $W/make.log || true`"

rm -rf $S
meson install -C _build --destdir $S > $W/install.log 2>&1 ||
	{ tail -30 $W/install.log >&2; exit 1; }
cd $S$B
file bin/update-mime-database
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
f=bin/update-mime-database
echo "$f:" `elfdump -L $f | egrep 'NEEDED|RPATH' | awk '{print $3}'`
case "`elfdump -L $f | egrep RPATH || true`" in
*build*|*stage*|*overlay*) echo "build.sh: $f: bad run path" >&2; exit 1 ;;
esac
for f in `find . -type f -print`; do
	# the magic of the scripts in freedesktop.org.xml names interpreters
	# in /usr/local/bin ("#! /usr/local/bin/python"): only data
	# (brim_shared_mime_info.stray for mkdist)
	case $f in ./share/mime/packages/freedesktop.org.xml) continue ;; esac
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
echo "`egrep -c '<mime-type ' share/mime/packages/freedesktop.org.xml` types, `egrep -c 'xml:lang=\"fr\"' share/mime/packages/freedesktop.org.xml` French descriptions"
xmllint --noout share/mime/packages/freedesktop.org.xml

# the database of the stage (in a copy: the package installs only the
# source XML) by the staged update-mime-database, then files recognized
# by the gio of brim_glib through it (XDG_DATA_DIRS: the copy only)
rm -rf $W/data
mkdir -p $W/data
cp -r share/mime $W/data/
./bin/update-mime-database -V $W/data/mime > $W/update.log 2>&1 ||
	{ tail -20 $W/update.log >&2; exit 1; }
ls $W/data/mime | tr '\n' ' '; echo
mkdir -p $W/t
printf '%%PDF-1.4\n%%\342\343\317\323\n' > $W/t/a-pdf
printf '\211PNG\r\n\032\n\0\0\0\rIHDR' > $W/t/b-png
printf '<?xml version="1.0"?>\n<svg xmlns="http://www.w3.org/2000/svg"/>\n' > $W/t/c-svg
printf '#!/bin/sh\necho\n' > $W/t/d-sh
printf 'GIF89a\001\0\001\0' > $W/t/e-gif
echo hello > $W/t/f.txt
gzip -c $W/t/d-sh > $W/t/g-gz
(
XDG_DATA_DIRS=$W/data
export XDG_DATA_DIRS
for f in a-pdf b-png c-svg d-sh e-gif f.txt g-gz; do
	t=`gio info -a standard::content-type $W/t/$f | sed -n 's/.*standard::content-type: //p'`
	echo "$f: $t"
	echo "$f $t" >> $W/t/types
done
)
want="a-pdf application/pdf
b-png image/png
c-svg image/svg+xml
d-sh text/x-shellscript
e-gif image/gif
f.txt text/plain
g-gz application/gzip"
if [ "`cat $W/t/types`" != "$want" ]; then
	echo "build.sh: wrong types" >&2; exit 1
fi

mkdir -p src/brim_shared_mime_info
cp $D/dl/shared-mime-info-$V.tar.bz2 $K/shared-mime-info-$V-irix.patch src/brim_shared_mime_info/
find . \( -type f -o -type l \) -print | sort | egrep -v '/locale/'
