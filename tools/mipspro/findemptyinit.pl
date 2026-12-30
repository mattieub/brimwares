#!/usr/brimbelle/bin/perl
# findemptyinit.pl FILE...: empty initializers (GNU C and C23), which
# MIPSpro c99 refuses: = {} or = { } (cc-3940, or cc-1029 for an
# element), a { } element of a table (its end marker, often), and a
# compound literal (type[]){}. Write { 0 }: the same zeros. Braces of a
# function or a statement (after ")", "else", "do") are left out.
# Not found: a table whose entries are all under an #if that is false on
# IRIX (empty after preprocessing, cc-3940), and a structure whose
# members all are (cc-1166): the build shows them (gmake -k for all).
use strict;
for my $f (@ARGV) {
	open my $fh, "<", $f or next;
	local $/;
	my $t = <$fh>;
	close $fh;
	$t =~ s{("(?:\\.|[^"\\\n])*")|'(?:\\.|[^'\\\n])*'|/\*.*?\*/|//[^\n]*}{
		defined $1 ? '""' : $& =~ /^'/ ? "'c'" : do { (my $x = $&) =~ tr/\n//cd; $x }
	}gse;
	$t =~ s{^[ \t]*#(?:\\\n|[^\n])*}{ (my $x = $&) =~ tr/\n//cd; $x }gme;
	while ($t =~ /\{\s*\}/g) {
		my $at = $-[0];
		my $before = substr($t, 0, $at);
		my $line = 1 + ($before =~ tr/\n//);
		(my $prev) = $before =~ /(\S)\s*$/;
		next unless defined $prev;
		my $kind;
		if ($prev eq "=" || $prev eq "," || $prev eq "{") {
			$kind = "empty initializer";
		} elsif ($prev eq ")" && $before =~ /\(\s*(?:const\s+|volatile\s+)*[A-Za-z_][\w\s]*(?:\[[^\]]*\]|\*)\s*\)\s*$/) {
			$kind = "empty compound literal";
		} else {
			next;
		}
		print "$f:$line: $kind\n";
	}
}
