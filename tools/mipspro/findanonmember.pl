#!/usr/brimbelle/bin/perl
# findanonmember.pl FILE...: anonymous structure or union members (C11
# and GNU C), which MIPSpro c99 refuses: cc-1565 "has no field" at each
# use of a member. Lists a struct or union nested in a struct or union
# and closed by "};" without a member name. Check each hit: a member
# under an #if that is false on IRIX does no harm.
use strict;
for my $f (@ARGV) {
	open my $fh, "<", $f or next;
	local $/;
	my $t = <$fh>;
	close $fh;
	# comments, strings, characters and preprocessor lines out, in one
	# pass (a string may hold // or /*), newlines kept
	$t =~ s{("(?:\\.|[^"\\\n])*")|'(?:\\.|[^'\\\n])*'|/\*.*?\*/|//[^\n]*}{
		defined $1 ? '""' : $& =~ /^'/ ? "'c'" : do { (my $x = $&) =~ tr/\n//cd; $x }
	}gse;
	$t =~ s{^[ \t]*#(?:\\\n|[^\n])*}{ (my $x = $&) =~ tr/\n//cd; $x }gme;
	my @stack;		# agg (struct or union body) or blk
	my $line = 1;
	my $pending = 0;	# struct/union seen, its { may follow
	my $start = 0;
	pos($t) = 0;
	while ($t =~ /\G(\n|\b(?:struct|union)\b|[{}();=,]|[^\n{}();=,]+?(?=\n|\b(?:struct|union)\b|[{}();=,])|.)/gcs) {
		my $tok = $1;
		if ($tok eq "\n") { $line++; next }
		if ($tok =~ /^(struct|union)$/) { $pending = 1; $start = $line; next }
		if ($tok eq "{") {
			push @stack, [$pending ? "agg" : "blk", $start];
			$pending = 0;
			next;
		}
		if ($tok eq "}") {
			my $top = pop @stack;
			next unless $top;
			if ($top->[0] eq "agg" && @stack && $stack[-1][0] eq "agg"
			    && $t =~ /\G(\s*);/gc) {
				print "$f:$top->[1]: anonymous member\n";
				$line += () = $1 =~ /\n/g;
			}
			next;
		}
		# "struct x *p" in a declaration or a parameter list, "struct x
		# v = { ... }": no structure body follows
		$pending = 0 if $tok =~ /^[();=,]$/;
	}
}
