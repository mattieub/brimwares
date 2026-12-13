# zu.pl FILE...: calls of the libc printf family (and err, warn) whose
# format has a z, t or j length modifier, even over several lines
foreach $f (@ARGV) {
	open(H, "< $f") || next;
	undef $/; $s = <H>; close(H);
	while ($s =~ /\b(printf|fprintf|dprintf|sprintf|snprintf|vsnprintf|asprintf|vprintf|vfprintf|err|errx|warn|warnx|report_error|rmt_write)\s*\(((?:[^;"]|"(?:[^"\\]|\\.)*")*?)\)\s*;/gs) {
		$fn = $1; $a = $2; $m = $&;
		next unless $a =~ /"[^"]*%[-+ #0-9.*]*[ztj][udixXo]/s;
		$line = 1 + (substr($s, 0, pos($s) - length($m)) =~ tr/\n//);
		($one = "$fn($a)") =~ s/\s+/ /g;
		print "$f:$line: ", substr($one, 0, 140), "\n";
	}
}
