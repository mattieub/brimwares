#!/bin/sh
# build.sh: build ATK, the accessibility toolkit of GTK 3, from
# at-spi2-core 2.62.2 (where ATK lives now) for brim_atk, with Meson
# (brim_meson), samu (brim_samurai) and gcc 4.7.4 (brim_gcc): Meson does
# not know MIPSpro. Only ATK (-Datk_only=true): no D-Bus, no
# accessibility bus. Install it in stage/brim_atk and check it.
set -e
V=2.62.2
D=${BRIM:-$HOME/brimbelle}
# the compilers write their temporary files in TMPDIR: keep them out of
# /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_atk
S=$D/stage/brim_atk
B=/usr/brimbelle
W=$D/build/atk
PATH=$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/at-spi2-core-$V.tar.xz | tar xf -
cd at-spi2-core-$V

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library.
# -Doptimization=2: the release buildtype would be -O3.
# -Datk_only=true: ATK alone; the rest of at-spi2-core (the bus, the
#   registry, the bridge of GTK to it) needs D-Bus, which brimbelle has
#   not, and GTK is built without its bridge (brim_gtk3).
# -Dx11=disabled: X11 is for the registry only.
F="-mabi=n32 -mips4 -mtune=r12000 -D_SGI_MP_SOURCE -I$B/include"
CC=gcc CFLAGS="$F" LDFLAGS="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
meson setup --prefix=$B --libdir=lib32 --wrap-mode=nodownload \
	-Doptimization=2 -Ddebug=false -Db_colorout=never -Ddefault_library=both \
	-Datk_only=true -Dx11=disabled -Dintrospection=disabled -Ddocs=false \
	-Duse_systemd=false \
	_build > $W/setup.log 2>&1 || { tail -30 $W/setup.log >&2; exit 1; }
egrep "Run-time dependency|Program (xgettext|msgfmt)" $W/setup.log || true
meson compile -C _build > $W/make.log 2>&1 || { tail -30 $W/make.log >&2; exit 1; }
echo "warnings: `grep -c 'warning:' $W/make.log || true`"

rm -rf $S
meson install -C _build --destdir $S > $W/install.log 2>&1 ||
	{ tail -30 $W/install.log >&2; exit 1; }
cd $S$B
file lib32/libatk-1.0.so.*.*
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
for f in lib32/libatk-1.0.so.*.*; do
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
sed -n '/^Requires/p;/^Libs/p;/^Cflags/p' lib32/pkgconfig/atk.pc
ls share/locale 2>/dev/null | wc -l

# ATK has no tests of its own in at-spi2-core. A program built by
# MIPSpro on the staged library built by gcc: the GObject types of ATK,
# a relation set, a role and its name (there and back), a state set, and
# an object with a role and a name
cat > $W/abi.c <<'EOC'
#include <stdio.h>
#include <string.h>
#include <atk/atk.h>

int
main (void)
{
	AtkObject *o = g_object_new (ATK_TYPE_OBJECT, NULL);
	AtkRelationSet *rs = atk_relation_set_new ();
	AtkStateSet *ss = atk_state_set_new ();
	int bad = 0;

	atk_object_set_name (o, "bouton");
	atk_object_set_role (o, ATK_ROLE_PUSH_BUTTON);
	atk_state_set_add_state (ss, ATK_STATE_FOCUSED);
	if (strcmp (atk_object_get_name (o), "bouton") != 0 ||
	    atk_object_get_role (o) != ATK_ROLE_PUSH_BUTTON ||
	    atk_role_for_name (atk_role_get_name (ATK_ROLE_PUSH_BUTTON)) != ATK_ROLE_PUSH_BUTTON ||
	    !atk_state_set_contains_state (ss, ATK_STATE_FOCUSED) ||
	    atk_state_set_contains_state (ss, ATK_STATE_VISIBLE) ||
	    atk_relation_set_get_n_relations (rs) != 0)
		bad = 1;
	printf ("atk %s: %s, %s: %s\n", atk_get_version (),
		atk_object_get_name (o), atk_role_get_name (atk_object_get_role (o)),
		bad ? "FAILED" : "ok");
	g_object_unref (rs);
	g_object_unref (ss);
	g_object_unref (o);
	return bad;
}
EOC
c99 -n32 -mips4 -O2 -I$S$B/include/atk-1.0 `pkg-config --cflags glib-2.0` \
	-o $W/abi $W/abi.c -L$S$B/lib32 -L$B/lib32 -latk-1.0 -lgobject-2.0 -lglib-2.0 \
	-rpath $B/lib32
_RLDN32_ROOT=$S:/ $W/abi || { echo "build.sh: the ABI test failed" >&2; exit 1; }

mkdir -p src/brim_atk
cp $D/dl/at-spi2-core-$V.tar.xz src/brim_atk/
find . \( -type f -o -type l \) -print | sort | egrep -v '/include/|/locale/'
echo "`find include -type f -print | wc -l` headers"
