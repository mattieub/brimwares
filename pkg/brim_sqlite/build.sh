#!/bin/sh
# build.sh: build SQLite 3.55.0 (the amalgamation of sqlite-autoconf) for
# brim_sqlite with gcc of brim_gcc 4.7.4, n32, MIPS IV, scheduled for the
# R12000, with the sqlite3 shell over brim_readline, and install it in
# stage/brim_sqlite.
#
# Not MIPSpro: at -O2 it does not optimize sqlite3VdbeExec (Olimit), and
# the library it gives dies of a bus error in speedtest1 at the first
# INSERT; with -OPT:Olimit=0, ld32 stops ("compact relocation buffer
# overflows"). brim_gcc is configured --disable-shared, so libgcc is
# linked statically into libsqlite3 (__clzdi2).
set -e
V=3550000
D=${BRIM:-$HOME/brimbelle}
# the compilers (gcc: /var/tmp/cc*) write their temporary files in
# TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_sqlite
S=$D/stage/brim_sqlite
B=/usr/brimbelle
W=$D/build/sqlite
PATH=$B/gcc-4.7/bin:$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL

rm -rf $W
mkdir -p $W
cd $W
gzip -dc $D/dl/sqlite-autoconf-$V.tar.gz | tar xf -
cd sqlite-autoconf-$V
# an install(1) of the BSD forms that the Makefile uses (install [-m MODE]
# FILE... DIR, install -d DIR): configure finds /sbin/install of IRIX,
# which takes other arguments (it put sqlite3.h in include/usr/people/...)
mkdir -p $W/bin
cat > $W/bin/install <<'EOI'
#!/bin/sh
m=755
d=
while :; do
	case $1 in
	-m) m=$2; shift 2 ;;
	-d) d=1; shift ;;
	*) break ;;
	esac
done
if [ -n "$d" ]; then
	mkdir -p "$@" && chmod $m "$@"
	exit
fi
n=$#
eval t=\"\${$n}\"
i=1
for f; do
	[ $i -lt $n ] || break
	b=`basename "$f"`
	rm -f "$t/$b"
	cp "$f" "$t/$b" && chmod $m "$t/$b" || exit 1
	i=`expr $i + 1`
done
EOI
chmod 755 $W/bin/install
# shell.c: setenv and unsetenv (the .prompt command), which IRIX lacks;
# sqlite3.c: the rebuilt FTS5 tombstone pages aligned on 8 bytes (their
# u64 keys gave a bus error in n32, where sizeof(Fts5Data) is 12)
# (the patch also has ext/misc/csv.c, of the full source tree: test.sh)
GIT_CEILING_DIRECTORIES=$D/build git apply -p1 --exclude=ext/misc/csv.c \
	$K/sqlite-3.55.0-irix.patch

# -std=gnu99: the <math.h> of IRIX gives INFINITY, trunc and log2 only
#   to C99.
# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (libsqlite3 is thread-safe and links libpthread).
# --all: FTS4, FTS5, R*Tree, Geopoly, sessions, dbpage, dbstat, carray.
# --disable-static: libsqlite3.a, built by gcc, would need libgcc
#   (__clzdi2) in every program linked with MIPSpro.
CC=$B/gcc-4.7/bin/gcc \
CFLAGS="-mabi=n32 -mips4 -mtune=r12000 -O2 -std=gnu99 -D_SGI_MP_SOURCE -Werror=implicit-function-declaration" \
CPPFLAGS=-D_SGI_SOURCE \
LDFLAGS="-mabi=n32 -L$B/lib32 -Wl,-rpath,$B/lib32" \
bash ./configure --prefix=$B --libdir=$B/lib32 --mandir=$B/share/man \
	--all --disable-static --disable-static-shell \
	--with-readline-cflags=-I$B/include \
	--with-readline-ldflags="-L$B/lib32 -lreadline" \
	> $W/configure.log 2>&1 || { tail -30 $W/configure.log >&2; exit 1; }
egrep -i 'readline|soname|pthread|rpath' $W/configure.log || true
# LDFLAGS.pthread: configure finds pthread_create in the libc of IRIX
#   (a stub) and leaves it empty, though the mutexes need libpthread.
# LDFLAGS.libsqlite3.soname: libsqlite3.so.0, as everywhere; configure
#   --soname=legacy tests -soname on a program, which ld32 refuses.
M="LDFLAGS.pthread=-lpthread LDFLAGS.libsqlite3.soname=-Wl,-soname,libsqlite3.so.0"
gmake $M > $W/make.log 2>&1 || {
	tail -30 $W/make.log >&2; exit 1; }

rm -rf $S
gmake install DESTDIR=$S INSTALL=$W/bin/install $M > $W/install.log 2>&1 || {
	tail -30 $W/install.log >&2; exit 1; }
cd $S$B
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi
ls -l lib32 bin | cut -c1-11,40-
for f in bin/sqlite3 lib32/libsqlite3.so.*.*; do
	echo "== $f"; elfdump -L $f | egrep 'SONAME|RPATH|NEEDED'
done
egrep 'Libs|Requires|Cflags' lib32/pkgconfig/sqlite3.pc

# the shell with the staged library: SQL, FTS5, JSON and math functions,
# and the FTS5 tombstones with 8-byte keys (a negative rowid), which gave
# a bus error before the patch
cat > $W/smoke.sql <<'EOS'
select sqlite_version();
create table t (a integer primary key, b text);
insert into t (b) values ('un'), ('deux'), ('trois');
select group_concat(b, ',') from t where a > 1;
create virtual table f using fts5(x);
insert into f values ('hello world'), ('bonjour le monde');
select x from f where f match 'monde';
select json_extract('{"a":[1,2,3]}', '$.a[2]');
select round(sqrt(2.0), 4), round(pi(), 5);
create virtual table ft using fts5(x, content='', contentless_delete=1);
begin;
insert into ft(rowid, x) values (-450, 'one'), (0, 'one'), (1, 'one'), (42, 'one');
commit;
begin;
replace into ft(rowid, x) values (-450, 'two');
replace into ft(rowid, x) values (0, 'two');
replace into ft(rowid, x) values (1, 'two');
replace into ft(rowid, x) values (42, 'two');
commit;
select count(*) from ft('two');
pragma compile_options;
EOS
LD_LIBRARYN32_PATH=$S$B/lib32 bin/sqlite3 < $W/smoke.sql > $W/smoke.out
sed -n 1,6p $W/smoke.out
printf '3.55.0\ndeux,trois\nbonjour le monde\n3\n1.4142|3.14159\n4\n' > $W/smoke.want
sed -n 1,6p $W/smoke.out | cmp -s - $W/smoke.want || {
	echo "build.sh: smoke test failed" >&2; exit 1; }
egrep 'THREADSAFE|ENABLE_FTS5|ENABLE_RTREE|COMPILER' $W/smoke.out

mkdir -p src/brim_sqlite
cp $D/dl/sqlite-autoconf-$V.tar.gz src/brim_sqlite/
cp $K/sqlite-3.55.0-irix.patch src/brim_sqlite/
# the script of the test suite (the full source tree: sqlite-src)
cp $K/test.sh src/brim_sqlite/
find . \( -type f -o -type l \) -print | sort
