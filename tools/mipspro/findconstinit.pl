#!/usr/brimbelle/bin/perl
# findconstinit.pl FILE...: the initializer of a static or file-scope
# object that uses a const variable (const u32 a = 5; static const u32
# b = a * 2;). That is not a constant expression in C; gcc 9.5 accepts
# it, gcc 4.7 and MIPSpro c99 refuse it (cc-1028, "The expression used
# must have a constant value"). In a function, make the object automatic
# (still computed at build time); at file scope, use an enum or a macro.
# Check each hit: a const variable of the same name elsewhere may be
# taken for the one used.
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
	my @lines = split /\n/, $t, -1;
	# the const scalar variables with an initializer
	my %c;
	for (@lines) {
		$c{$1} = 1 if /\bconst\s+(?:(?:unsigned|signed|long|short)\s+)*[A-Za-z_]\w*\s+([A-Za-z_]\w*)\s*=\s*[^{\s]/;
	}
	next unless %c;
	my $re = join "|", map { quotemeta } keys %c;
	my $depth = 0;
	my $n = 0;
	for my $l (@lines) {
		$n++;
		if (($depth == 0 || $l =~ /\bstatic\b/)
		    && $l =~ /^\s*[^#(]*?\b([A-Za-z_]\w*)\s*(?:\[[^\]]*\])?\s*=\s*(.*)/) {
			my ($name, $init) = ($1, $2);
			$init =~ s/\bsizeof\s*\(?[^)]*\)?//g;
			if ($init =~ /\b($re)\b/ && $1 ne $name) {
				print "$f:$n: $l\n";
			}
		}
		$depth += () = $l =~ /\{/g;
		$depth -= () = $l =~ /\}/g;
		$depth = 0 if $depth < 0;
	}
}
