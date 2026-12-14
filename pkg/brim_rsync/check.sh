#!/usr/brimbelle/bin/bash
# check.sh RSYNC [PEER]: functional tests of brim_rsync (its test suite,
# runtests.py, needs Python 3, which IRIX does not have).
# RSYNC is the rsync under test, the client; PEER (default RSYNC) runs on
# the other side: the server started by a remote shell that runs it on
# this system (lsh), and the daemon. The trees are compared by brim_perl
# (type, mode, size, mtime, MD5 of the content, link target, hard-link
# groups), not by rsync. Each test prints "ok" or "FAIL"; the exit
# status is 1 if one fails. Works in $TMPDIR/rsync-check.PID, removed
# when every test passes.
R=$1
P=${2:-$1}
B=/usr/brimbelle
PERL=$B/bin/perl
if [ ! -x "$R" ] || [ ! -x "$P" ]; then
	echo "usage: check.sh RSYNC [PEER]" >&2; exit 2
fi
T=${TMPDIR:-/var/tmp}/rsync-check.$$
rm -rf $T
mkdir -p $T
cd $T || exit 2
PORT=$((28000 + $$ % 1000))
pass=0
fail=0
ok() { echo "ok   $1"; pass=$((pass + 1)); }
ko() { echo "FAIL $1"; fail=$((fail + 1)); }
t() {	# NAME COMMAND...: the test passes if COMMAND succeeds
	local n=$1; shift
	if "$@" >> $T/out 2>&1; then ok "$n"; else ko "$n"; fi
}
to() {	# NAME FILE COMMAND...: as t, with the output of COMMAND in FILE
	local n=$1 f=$2; shift 2
	if "$@" > $f 2>&1; then ok "$n"; else ko "$n"; fi
}
echo "rsync: `$R --version | head -1`"
echo "peer:  $P"

# the remote shell: runs the command it is given on this system, through
# a shell as ssh does
cat > $T/lsh <<'EOF'
#!/bin/sh
# lsh [-l USER] HOST COMMAND...
if [ "$1" = -l ]; then shift; shift; fi
shift
exec /bin/sh -c "$*"
EOF
chmod 755 $T/lsh
RS="-e $T/lsh --rsync-path=$P"

# snap DIR: one line per entry, sorted by path
snap() {
	(cd "$1" && $PERL -MDigest::MD5 -e '
	my (%ino, @out);
	sub walk {
		my $d = shift;
		opendir my $D, $d or die "$d: $!";
		my @e = sort grep { $_ ne "." && $_ ne ".." } readdir $D;
		closedir $D;
		for my $e (@e) {
			my $p = $d eq "." ? $e : "$d/$e";
			my @s = lstat $p or die "$p: $!";
			my ($l, $dir, $f, $pi) = (-l _, -d _, -f _, -p _);
			my $mode = sprintf "%04o", $s[2] & 07777;
			my $what;
			if ($l) { $what = "l " . readlink $p; $mode = "-" }
			elsif ($dir) { $what = "d" }
			elsif ($pi) { $what = "p" }
			elsif ($f) {
				open my $F, "<", $p or die "$p: $!"; binmode $F;
				$what = "f $s[7] " . Digest::MD5->new->addfile($F)->hexdigest;
			} else { $what = "?" }
			# IRIX cannot set the time of a symbolic link (no lutimes)
			my $mt = $l ? "-" : $s[9];
			# hard links: only those inside the tree (--link-dest links
			# files to another tree)
			my $k = $dir ? "" : "$s[0]:$s[1]";
			if ($k ne "") { $ino{$k} = [$p, 0] unless $ino{$k}; $ino{$k}[1]++ }
			push @out, ["$p $what $mode $mt", $k];
			walk($p) if $dir && !$l;
		}
	}
	walk(".");
	for (@out) {
		my ($line, $k) = @$_;
		$line .= " hl=$ino{$k}[0]" if $k ne "" && $ino{$k}[1] > 1;
		print "$line\n";
	}')
}
same() {	# DIR1 DIR2: same trees
	snap "$1" > $T/snap1 && snap "$2" > $T/snap2 && cmp -s $T/snap1 $T/snap2 && return 0
	diff $T/snap1 $T/snap2 | head -10
	return 1
}
stat_of() {	# NAME FILE: a number of the --stats output in FILE
	$PERL -ne 'if (/^'"$1"': ([\d,]+)/) { ($n = $1) =~ s/,//g; print $n }' $2
}

# the source tree: files of every size (pseudo-random content), names
# with spaces, a Latin-1 byte, a leading -, shell characters; symbolic
# links (relative, absolute, dangling), hard links, a FIFO, an empty
# directory, a deep path, a sparse file, modes and old times
gen() {
	local s=$1
	mkdir -p $s/sub/empty "$s/with space" $s/ro
	$PERL -e '
	srand(42);
	sub mk { my ($f, $n) = @_; open my $F, ">", $f or die "$f: $!"; binmode $F;
		my $b = ""; $b .= pack("N", int rand 4294967296) while length $b < $n;
		print $F substr($b, 0, $n); close $F }
	my $s = shift;
	mk("$s/f$_", $_) for 0, 1, 100, 4095, 4096, 4097, 65539;
	mk("$s/big.bin", 8 * 1024 * 1024);
	mk("$s/mid.bin", 1024 * 1024 + 17);
	mk("$s/sub/a.txt", 3000);
	mk("$s/sub/b.o", 2000);
	mk("$s/with space/c d", 500);
	mk("$s/-dash", 10);
	mk("$s/caf\351", 20);
	mk("$s/a*b?c[d]", 30);
	mk("$s/ro/readonly", 40);
	open my $F, ">", "$s/sparse" or die; seek $F, 10 * 1024 * 1024, 0; print $F "end"; close $F;
	my $d = "$s/sub"; for (1 .. 40) { $d .= "/level$_"; mkdir $d or die } mk("$d/deep", 77);
	' $s
	ln -s ../f100 $s/sub/rel
	ln -s /usr/brimbelle/bin $s/abs
	ln -s nowhere $s/dangling
	ln $s/f4096 $s/hard1
	ln $s/f4096 $s/sub/hard2
	mkfifo $s/sub/fifo
	chmod 600 $s/f100
	chmod 444 $s/ro/readonly
	chmod 555 $s/ro
	chmod 700 $s/sub/empty
	touch -t 200101011200 $s/f1 "$s/with space/c d"
	touch -t 199912312359 $s/sub
}
gen $T/src

# 1-2: local copy, then a run that has nothing to do
t "local copy -aH" $R -aH $T/src/ $T/l
t "  same tree" same $T/src $T/l
$R -aHi $T/src/ $T/l > $T/itemize 2>&1
t "  second run changes nothing" test ! -s $T/itemize

# 3-4: through the remote shell, push and pull
t "remote push -aH" $R -aH $RS $T/src/ localhost:$T/r
t "  same tree" same $T/src $T/r
t "remote pull -aH" $R -aH $RS localhost:$T/src/ $T/p
t "  same tree" same $T/src $T/p

# 5: changes, sent by the delta algorithm
$PERL -e '
	my $s = shift;
	open my $F, "+<", "$s/big.bin" or die; seek $F, 4000000, 0; print $F "x" x 100; close $F;
	local $/; open $F, "<", "$s/mid.bin" or die; my $c = <$F>; close $F;
	open $F, ">", "$s/mid.bin" or die; print $F "INSERT" . $c; close $F;
	open $F, ">>", "$s/f65539" or die; print $F "appended"; close $F;
	truncate "$s/f4097", 2000 or die;
' $T/src
to "local delta (--no-whole-file)" $T/stats1 $R -aH --no-whole-file --stats $T/src/ $T/l
t "  same tree" same $T/src $T/l
t "  matched data" test "`stat_of 'Matched data' $T/stats1`" -gt 8000000
to "remote delta" $T/stats2 $R -aH --stats $RS $T/src/ localhost:$T/r
t "  same tree" same $T/src $T/r
t "  matched data" test "`stat_of 'Matched data' $T/stats2`" -gt 8000000

# 6: compression (the zlib in rsync), every choice and two levels
for c in zlib zlibx; do
	for z in 1 9; do
		t "compression $c level $z" $R -aH -z --compress-choice=$c \
			--compress-level=$z $RS $T/src/ localhost:$T/z$c$z
		t "  same tree" same $T/src $T/z$c$z
	done
done

# 7: same size and time, other content: skipped without -c, sent with -c
$PERL -e 'open my $F, "+<", shift or die; print $F "Z" x 50; close $F' $T/l/sub/a.txt
touch -r $T/src/sub/a.txt $T/l/sub/a.txt
$R -aH $T/src/ $T/l
t "quick check skips same size and time" sh -c "! cmp -s $T/src/sub/a.txt $T/l/sub/a.txt"
t "--checksum sends it" $R -aHc $T/src/ $T/l
t "  same tree" same $T/src $T/l
for c in md4 md5; do
	$PERL -e 'open my $F, "+<", shift or die; print $F "Y" x 50; close $F' $T/r/sub/a.txt
	touch -r $T/src/sub/a.txt $T/r/sub/a.txt
	t "remote --checksum --checksum-choice=$c" $R -aHc --checksum-choice=$c $RS \
		$T/src/ localhost:$T/r
	t "  same tree" same $T/src $T/r
done

# 8: deletions, with a backup directory
cp $T/src/f100 $T/f100.saved
rm $T/src/f100
rm -r "$T/src/with space"
t "--delete --backup-dir" $R -aH --delete --backup --backup-dir=$T/bak $T/src/ $T/l
t "  same tree" same $T/src $T/l
t "  deleted file in the backup" cmp $T/f100.saved $T/bak/f100
t "  deleted directory in the backup" test -f "$T/bak/with space/c d"
t "remote --delete" $R -aH --delete $RS $T/src/ localhost:$T/r
t "  same tree" same $T/src $T/r

# 9: filter rules
t "--exclude, --filter merge file" sh -c "printf '%s\n' '- *.o' '- /sub/level1/' '+ *' > $T/rules &&
	$R -a --exclude='*.bin' --filter='merge $T/rules' $T/src/ $T/flt"
t "  excluded files absent" sh -c "test ! -f $T/flt/big.bin && test ! -f $T/flt/sub/b.o &&
	test ! -d $T/flt/sub/level1"
t "  other files present" sh -c "cmp $T/src/sub/a.txt $T/flt/sub/a.txt && test -f $T/flt/sparse"
t "--files-from" sh -c "printf '%s\n' f1 sub/a.txt > $T/list &&
	$R -a --files-from=$T/list $T/src/ $T/ff && test -f $T/ff/f1 && test -f $T/ff/sub/a.txt &&
	test \`find $T/ff -type f -print | wc -l\` -eq 2"

# 10: --link-dest: unchanged files become hard links to the old copy
t "--link-dest" $R -aH --link-dest=$T/l $T/src/ $T/ld
t "  same tree" same $T/src $T/ld
t "  hard links to the --link-dest copy" $PERL -e '
	my ($a, $b) = @ARGV; my $n = 0;
	for my $f ("f4095", "big.bin", "sub/a.txt") { $n++ if (stat "$a/$f")[1] == (stat "$b/$f")[1] }
	exit($n == 3 ? 0 : 1)' $T/l $T/ld

# 11: --inplace, --append-verify
$PERL -e 'open my $F, "+<", shift or die; seek $F, 123456, 0; print $F "inplace"; close $F' $T/src/big.bin
t "--inplace" $R -aH --inplace --no-whole-file $T/src/ $T/l
t "  same tree" same $T/src $T/l
# (--append skips the files that are not shorter there: one file only)
$PERL -e 'open my $F, ">>", shift or die; print $F "more data" x 100; close $F' $T/src/f65539
t "--append-verify" $R -a --append-verify $RS $T/src/f65539 localhost:$T/r/f65539
t "  same file" cmp $T/src/f65539 $T/r/f65539

# 12: sparse files, and a file over 2 GiB (64-bit offsets)
t "--sparse" $R -aS $T/src/sparse $T/sp/
t "  same content" cmp $T/src/sparse $T/sp/sparse
t "  still sparse" $PERL -e 'exit((lstat shift)[12] * 512 < 1048576 ? 0 : 1)' $T/sp/sparse
$PERL -e 'open my $F, ">", shift or die; seek $F, 2 ** 31 + 4096, 0; print $F "beyond 2 GiB"; close $F' $T/huge
t "file over 2 GiB" $R -aS $RS $T/huge localhost:$T/hg/
# (cmp reads 2 GiB slowly: the size, and the blocks around 2 GiB and at
# the end, which hold the data)
t "  same size, same data at 2 GiB and at the end" $PERL -e '
	my ($a, $b) = @ARGV;
	exit 1 unless -s $a == -s $b;
	for my $o (2 ** 31 - 65536, -s $a - 65536) {
		my @d;
		for my $f ($a, $b) {
			open my $F, "<", $f or die; binmode $F; seek $F, $o, 0;
			read $F, my $x, 131072; push @d, $x;
		}
		exit 1 unless $d[0] eq $d[1];
	}
	exit 0' $T/huge $T/hg/huge
rm -f $T/huge $T/hg/huge

# 13: older protocols
for v in 29 30 31; do
	t "protocol $v" $R -aH --protocol=$v $RS $T/src/ localhost:$T/proto$v
	t "  same tree" same $T/src $T/proto$v
done

# 14: batch files
$R -aH $T/l/ $T/b1
$R -aH $T/l/ $T/b2
$PERL -e 'open my $F, "+<", shift or die; seek $F, 777, 0; print $F "batch"; close $F' $T/src/mid.bin
t "--write-batch" $R -aH --write-batch=$T/batch $T/src/ $T/b1
t "--read-batch" $R -aH --read-batch=$T/batch $T/b2
t "  same tree" same $T/src $T/b2

# 15: file names converted by the IRIX iconv: Latin-1 here, UTF-8 there
t "--iconv=ISO8859-1,UTF-8" $R -aH --iconv=ISO8859-1,UTF-8 $RS $T/src/ localhost:$T/ic
t "  UTF-8 name" test -f "$T/ic/caf"`printf '\303\251'`
t "  back to Latin-1" $R -aH --iconv=ISO8859-1,UTF-8 $RS localhost:$T/ic/ $T/ic2
t "  same tree" same $T/src $T/ic2

# 16: an unreadable file: exit status 23, the others are copied
$R -aH $T/src/ $T/u
chmod 000 $T/u/f4095
$R -a $T/u/ $T/u2 > /dev/null 2>&1
t "unreadable file: exit status 23" test $? -eq 23
t "  the other files copied" cmp $T/src/big.bin $T/u2/big.bin
chmod 644 $T/u/f4095

# 17: the daemon (rsync://), with and without authentication
mkdir -p $T/dmod $T/dauth
echo "tester:sesame" > $T/secrets
chmod 600 $T/secrets
cat > $T/rsyncd.conf <<CONF
use chroot = no
pid file = $T/rsyncd.pid
log file = $T/rsyncd.log
port = $PORT
address = 127.0.0.1
[mod]
	path = $T/dmod
	read only = no
[auth]
	path = $T/dauth
	read only = no
	auth users = tester
	secrets file = $T/secrets
CONF
$P --daemon --no-detach --config=$T/rsyncd.conf &
dpid=$!
i=0
until $R rsync://127.0.0.1:$PORT/ > /dev/null 2>&1 || [ $i -ge 20 ]; do
	i=$((i + 1)); sleep 1
done
t "daemon listing" sh -c "$R rsync://127.0.0.1:$PORT/ | grep '^mod'"
t "daemon push" $R -aH $T/src/ rsync://127.0.0.1:$PORT/mod/
# without chroot, the daemon munges the symbolic links it stores
# (munge symlinks, rsyncd.conf(5)) and restores them when it sends them
t "  symbolic link munged in the module" sh -c "ls -l $T/dmod/abs | grep 'rsyncd-munged.*usr/brimbelle/bin'"
t "daemon pull" $R -aH rsync://127.0.0.1:$PORT/mod/ $T/dpull
t "  same tree as the source" same $T/src $T/dpull
t "daemon authentication" env RSYNC_PASSWORD=sesame $R -a $T/src/sub/ \
	rsync://tester@127.0.0.1:$PORT/auth/
t "  wrong password refused" sh -c "! RSYNC_PASSWORD=wrong $R -a $T/src/sub/ \
	rsync://tester@127.0.0.1:$PORT/auth/x/"
kill $dpid
wait $dpid 2> /dev/null

echo "$pass passed, $fail failed"
if [ $fail -eq 0 ]; then
	# (not chmod -R: on IRIX it follows the symbolic links)
	find $T -type d -exec chmod u+w {} \;
	cd /
	rm -rf $T
	exit 0
fi
echo "kept: $T (command output in $T/out)"
exit 1
