#!/usr/brimbelle/bin/perl
# findrestrictcopy.pl FILE... (or -f LIST): assignments of a local
# structure through a restrict pointer parameter (p->m = x; or *p = x;),
# which MIPSpro -O2 may drop when it is the last store of the function and
# x comes from function results (brimbelle tools/mipspro, bug 6). Restrict pointer types made by
# typedef (typedef T * restrict name;) count too. Check each hit: the
# compiler is wrong only in that case, and right if x is a scalar.
use strict; use warnings;
my $R = qr/(?:restrict|__restrict__|__restrict|_Restrict|[A-Z_]+_RESTRICT)/;
my $scalar = qr/^(?:(?:const|volatile|static|register|unsigned|signed)\s+)*
	(?:char|short|int|long|float|double|_Bool|bool|size_t|ssize_t|
	[a-z_0-9]*int[0-9]*_t|png_(?:byte|uint_\d+|int_\d+|fixed_point|size_t)|
	off_t|time_t)\b/x;
# -f LIST: the file names are in LIST, one per line (big trees)
if (@ARGV == 2 && $ARGV[0] eq '-f') {
	open my $l, '<', $ARGV[1] or die "$ARGV[1]: $!";
	@ARGV = map { chomp; $_ } <$l>;
	close $l;
}
my (%rtype, %stype);
# zlib types, often from headers outside the files given
$stype{$_} = 1 for qw(uInt uLong uLongf Byte Bytef voidp voidpf charf intf);
# first pass: the restrict pointer types of every file, and the types that
# are pointers or arithmetic types (not structures)
for my $f (@ARGV) {
	open my $h, '<', $f or die "$f: $!";
	while (<$h>) {
		$rtype{$1} = 1 if /typedef\s+[^;]*\*\s*$R\s+(\w+)\s*;/;
		$stype{$1} = 1 if /typedef\s+[^;{]*\*\s*(?:const\s+)?(\w+)\s*;/;
		$stype{$1} = 1 if /typedef\s+(?:(?:unsigned|signed|const|long|short)\s+)*(?:char|short|int|long|float|double)\s+(\w+)\s*;/;
	}
	close $h;
}
my $rt = %rtype ? join '|', map quotemeta, keys %rtype : 'NO_TYPE_AT_ALL';
for my $f (@ARGV) {
	open my $h, '<', $f or die "$f: $!";
	my @l = <$h>; close $h;
	my $i = 0;
	while ($i < @l) {
		# a function definition: a line starting in column 0 with an
		# identifier followed by "(", up to the "{" at column 0
		if ($l[$i] =~ /^[A-Za-z_]\w*\s*\(/ || $l[$i] =~ /^[A-Za-z_][\w\s\*]*\s\**[A-Za-z_]\w*\s*\(/) {
			my $j = $i; my $head = '';
			while ($j < @l && $l[$j] !~ /^\{/ && $j < $i + 12) { $head .= $l[$j]; $j++ }
			if ($j < @l && $l[$j] =~ /^\{/ && $head !~ /;\s*$/) {
				my %rp;
				$rp{$1} = 1 while $head =~ /\*\s*(?:const\s+)?$R\s+(\w+)/g;
				$rp{$1} = 1 while $head =~ /\b(?:$rt)\s+(\w+)/g;
				my $k = $j + 1; my %local;
				while ($k < @l && $l[$k] !~ /^\}/) {
					my $s = $l[$k];
					if ($s =~ /^\s+((?:struct\s+)?[A-Za-z_][\w\s]*?)\s+(\w+)\s*(?:=[^;]*)?;/ && $s !~ /\*/ && $s !~ /^\s+return\b/) {
						my ($t, $v) = ($1, $2);
						(my $b = $t) =~ s/^(?:(?:const|volatile|static|register)\s+)*//;
						$local{$v} = $t unless $t =~ $scalar || $stype{$b};
					}
					if (%rp) {
						for my $p (keys %rp) {
							if ($s =~ /(?:\b\Q$p\E\s*->\s*[\w.\[\]>-]+|\*\s*\Q$p\E)\s*=\s*(\w+)\s*;/ && exists $local{$1}) {
								print "$f:", $k + 1, ": ($local{$1} $1) $s";
							}
						}
					}
					$k++;
				}
				$i = $k; next;
			}
		}
		$i++;
	}
}
