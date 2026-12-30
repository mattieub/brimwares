#!/usr/brimbelle/bin/perl
# findzeroarray.pl FILE...: list the arrays declared with a size of 0
# (GNU C, the "struct hack" before C99), which MIPSpro refuses (cc-1094,
# "The constant array dimension size is not a positive integral type").
# The cure: [1] (the offset of the member does not change; check that
# nothing counts on sizeof), or the [] of C99 when the structure is not
# itself a member of a structure or a union.
use strict;
use warnings;

my $hits = 0;
for my $f (@ARGV) {
	open(my $fh, "<", $f) or do { warn "$f: $!\n"; next; };
	local $/;
	my $t = <$fh>;
	close $fh;
	# comments and strings out, newlines kept (for the line numbers)
	$t =~ s{/\*.*?\*/}{ my $c = $&; $c =~ tr/\n//cd; $c }gse;
	$t =~ s{//[^\n]*}{}g;
	$t =~ s{"(?:\\.|[^"\\\n])*"}{""}g;
	$t =~ s{'(?:\\.|[^'\\\n])*'}{''}g;
	my $n = 0;
	for my $l (split /\n/, $t, -1) {
		$n++;
		next if $l =~ /^\s*#/;
		# a declaration, at the start of the line or after { or ; :
		# type words, then a name with [0], then ; or , or =
		while ($l =~ /(?:^|[{;])\s*((?:[A-Za-z_]\w*[\s\*]+)+)\**\s*([A-Za-z_]\w*)\s*\[\s*0\s*\]\s*[;,=]/g) {
			my ($type, $name) = ($1, $2);
			next if $type =~ /^(?:return|case|goto|else|do|sizeof)\b/;
			print "$f:$n: $name\[0]\n";
			$hits++;
		}
	}
}
exit 0;
