#!/bin/sh
# build.sh: build libogg 1.3.6 for brim_libogg with MIPSpro, brim_bash and
# brim_gmake, and install it in stage/brim_libogg.
# CHECK=1 also runs the test suite (results in build/libogg/check.log).
set -e
V=1.3.6
D=${BRIM:-$HOME/brimbelle}
# the compilers (MIPSpro: /tmp/ctm*, gcc: /var/tmp/cc*) and the tests
# write their temporary files in TMPDIR: keep them out of /tmp
TMPDIR=$D/build/tmp
mkdir -p $TMPDIR
export TMPDIR
K=$D/pkg/brim_libogg
S=$D/stage/brim_libogg
B=/usr/brimbelle
W=$D/build/libogg
PATH=$B/bin:/usr/sbin:/usr/bsd:/sbin:/usr/bin:/etc:/usr/etc
export PATH
CONFIG_SHELL=$B/bin/bash
export CONFIG_SHELL
F="-n32 -mips4 -TARG:proc=r12000 -O2 -D_SGI_MP_SOURCE -diag_error 1035,1196"

rm -rf $W
mkdir -p $W
cd $W
xz -dc $D/dl/libogg-$V.tar.xz | tar xf -
cd libogg-$V

# -D_SGI_MP_SOURCE: errno is (*__oserror()), as in every brimbelle
#   library (any program may load it with libpthread).
# -diag_error 1035,1196: #error and implicit declarations are errors.
# -TARG:proc=r12000: the scheduling does not depend on the
#   /etc/compiler.defaults of the build system.
# configure puts its own flags for the IRIX cc before these: -O2 -w
#   -signed (char is signed, as on the other systems of libogg).
CC="c99 -n32" CFLAGS="$F" \
bash ./configure --prefix=$B --libdir=$B/lib32 \
	--disable-dependency-tracking --enable-shared --enable-static
egrep '^CFLAGS =' Makefile
gmake

if [ -n "$CHECK" ]; then
	if gmake check > $W/check.log 2>&1; then r=PASS; else r=FAIL; fi
	echo "$r: gmake check" | tee -a $W/check.log
	egrep '^# (TOTAL|PASS|SKIP|XFAIL|FAIL|XPASS|ERROR)|^(FAIL|ERROR|XPASS):' \
		$W/check.log || true
fi

rm -rf $S
gmake install DESTDIR=$S
cd $S$B
rm -f lib32/*.la
rm -rf share/doc
sh $D/tools/errnocheck.sh $S > $W/errno.list
if [ -s $W/errno.list ]; then
	echo "build.sh: global errno in:" >&2; cat $W/errno.list >&2; exit 1
fi

# the staged library, from a program built like a user's: 300 packets of
# 0 to 2990 bytes, put into pages of a stream, then read back from the
# bytes of those pages, through ogg_sync, and compared
cat > $W/rt.c <<'EOC'
#include <stdio.h>
#include <string.h>
#include <ogg/ogg.h>
static unsigned char buf[1 << 20];
static long nbuf;
static void page (ogg_page *og)
{
	memcpy (buf + nbuf, og->header, og->header_len); nbuf += og->header_len;
	memcpy (buf + nbuf, og->body, og->body_len); nbuf += og->body_len;
}
int main (void)
{
	ogg_stream_state os, is;
	ogg_sync_state oy;
	ogg_page og;
	ogg_packet op;
	unsigned char data[3000];
	int i, n = 0, pages = 0;
	for (i = 0; i < 3000; i++)
		data[i] = (unsigned char) (i * 7 + 3);
	ogg_stream_init (&os, 0x12345678);
	for (i = 0; i < 300; i++) {
		op.packet = data; op.bytes = (i * 10) % 3000;
		op.b_o_s = i == 0; op.e_o_s = i == 299;
		op.granulepos = i; op.packetno = i;
		ogg_stream_packetin (&os, &op);
		while (ogg_stream_pageout (&os, &og)) page (&og), pages++;
	}
	while (ogg_stream_flush (&os, &og)) page (&og), pages++;
	ogg_sync_init (&oy);
	ogg_stream_init (&is, 0x12345678);
	memcpy (ogg_sync_buffer (&oy, nbuf), buf, nbuf);
	ogg_sync_wrote (&oy, nbuf);
	while (ogg_sync_pageout (&oy, &og) == 1) {
		if (ogg_page_serialno (&og) != 0x12345678)
			return fprintf (stderr, "wrong serial number\n"), 1;
		ogg_stream_pagein (&is, &og);
		while (ogg_stream_packetout (&is, &op) == 1) {
			if (op.bytes != (n * 10) % 3000 || op.packetno != n
			    || memcmp (op.packet, data, op.bytes) != 0)
				return fprintf (stderr, "packet %d differs\n", n), 1;
			n++;
		}
	}
	if (n != 300)
		return fprintf (stderr, "%d packets read back\n", n), 1;
	printf ("libogg: 300 packets in %d pages (%ld bytes), read back ok\n",
		pages, nbuf);
	return 0;
}
EOC
c99 -n32 -mips4 -O2 -diag_error 1196 -I$S$B/include -o $W/rt $W/rt.c \
	-L$S$B/lib32 -logg -rpath $B/lib32
(
LD_LIBRARYN32_PATH=$S$B/lib32
export LD_LIBRARYN32_PATH
if $W/rt > $W/rt.out 2>&1; then :; else
	echo "build.sh: round trip:" >&2; cat $W/rt.out >&2; exit 1
fi
cat $W/rt.out
)	# no "|| exit 1": it would turn off set -e in the subshell
elfdump -L $W/rt | egrep 'NEEDED' | egrep 'libogg' > /dev/null || {
	echo "build.sh: rt is not linked with the shared libogg" >&2; exit 1; }
for f in lib32/libogg.so.*.*; do
	echo "== $f"; elfdump -L $f | egrep 'SONAME|RPATH|NEEDED'
done
mkdir -p src/brim_libogg
cp $D/dl/libogg-$V.tar.xz src/brim_libogg/
