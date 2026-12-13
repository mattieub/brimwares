# zf.pl FILE...: name of the call each format with %z/%t/%j belongs to
foreach $f (@ARGV) {
	open(H, "< $f") || next; undef $/; $s = <H>; close(H);
	while ($s =~ /"(?:[^"\\\n]|\\.)*%[-+ #0-9.*]*[ztj][udixXo](?:[^"\\\n]|\\.)*"/g) {
		$p = pos($s) - length($&);
		$pre = substr($s, $p > 400 ? $p - 400 : 0, $p > 400 ? 400 : $p);
		# last identifier followed by ( whose parenthesis is still open
		$fn = "?"; while ($pre =~ /([A-Za-z_][A-Za-z0-9_]*)\s*\(/g) { $fn = $1; }
		$n{$fn}++;
	}
}
foreach $k (sort keys %n) { print "$n{$k}\t$k\n"; }
