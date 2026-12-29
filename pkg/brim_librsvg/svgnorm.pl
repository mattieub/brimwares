# svgnorm.pl IN.svg: the SVG with its path data (d="...") written out in
# full, as the grammar of SVG paths reads it: a space between every
# command and number, and the two flags of an arc (one character each,
# "a1 1 0 00-1.02 1") apart. The drawing must not change.
use strict; use warnings;
local $/; my $s = <>;
$s =~ s{\bd=(["'])(.*?)\1}{
	my ($q, $d) = ($1, $2); my @out; my $cmd = ''; my $k = 0;
	pos($d) = 0;
	while (pos($d) < length $d) {
		if ($d =~ /\G[\s,]+/gc) { next }
		if ($d =~ /\G([MmZzLlHhVvCcSsQqTtAa])/gc) { $cmd = $1; $k = 0; push @out, $1; next }
		if (lc $cmd eq 'a' && ($k % 7 == 3 || $k % 7 == 4) && $d =~ /\G([01])/gc) { push @out, $1; $k++; next }
		if ($d =~ /\G([-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?)/gc) { push @out, $1; $k++; next }
		die "bad path at " . pos($d) . ": " . substr($d, pos($d), 10) . "\n";
	}
	"d=$q" . join(" ", @out) . $q
}ge;
print $s;
