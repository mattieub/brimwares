#!/usr/brimbelle/bin/perl
# findstalemember.pl FILE...: list the places where MIPSpro -O2 may keep
# a stale member of a structure (brimbelle tools/mipspro, bug 7): in a
# function, an automatic structure X whose member is tested against a
# constant by the first operand of &&,
#     if (X.m == K && ...)    (or <, <=, >, >=, or !X.m)
# a body that passes the address of X to a function (which may change X),
#     { ... f (&X) ... }
# and X.m read again after the if: at -O2 the read may use the value that
# the test gave (here K), not the one f() stored. Candidates only (K may
# be a variable, which is right); the cure is to compile the file at -O1.
use strict;
use warnings;

my $hits = 0;

# the text from position $i (at an opening bracket) to its closing one
sub balanced {
	my ($t, $i) = @_;
	my $open = substr($t, $i, 1);
	my $close = $open eq "(" ? ")" : "}";
	my $d = 0;
	for (my $j = $i; $j < length $t; $j++) {
		my $c = substr($t, $j, 1);
		$d++ if $c eq $open;
		$d-- if $c eq $close;
		return $j if $d == 0;
	}
	return -1;
}

# the operands of && at the top level of a condition, or none if it has
# a || at the top level
sub conjuncts {
	my ($c) = @_;
	my @ops;
	my $d = 0;
	my $cur = "";
	for (my $j = 0; $j < length $c; $j++) {
		my $ch = substr($c, $j, 1);
		if ($ch eq "(" || $ch eq "[") { $d++ }
		elsif ($ch eq ")" || $ch eq "]") { $d-- }
		elsif ($d == 0 && substr($c, $j, 2) eq "||") { return () }
		elsif ($d == 0 && substr($c, $j, 2) eq "&&") {
			push @ops, $cur; $cur = ""; $j++; next;
		}
		$cur .= $ch;
	}
	push @ops, $cur;
	return @ops;
}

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
	# the function bodies: a { at the top level after a )
	my $d = 0;
	for (my $i = 0; $i < length $t; $i++) {
		my $c = substr($t, $i, 1);
		if ($c eq "{") {
			if ($d == 0 && substr($t, 0, $i) =~ /\)\s*$/) {
				my $e = balanced($t, $i);
				last if $e < 0;
				scan($f, $t, $i, $e);
				$i = $e;
				next;
			}
			$d++;
		} elsif ($c eq "}") {
			$d-- if $d > 0;
		}
	}
}
exit($hits ? 0 : 1);

sub scan {
	my ($f, $t, $b, $e) = @_;
	my $body = substr($t, $b, $e - $b + 1);
	while ($body =~ /\bif\s*\(/g) {
		my $p = pos($body) - 1;
		my $q = balanced($body, $p);
		next if $q < 0;
		my $cond = substr($body, $p + 1, $q - $p - 1);
		my @ops = conjuncts($cond);
		next unless @ops >= 2;
		my ($x, $m) = $ops[0] =~
		    /^\s*(?:!\s*(\w+)\s*\.\s*(\w+)|(\w+)\s*\.\s*(\w+)\s*(?:==|<=?|>=?)\s*[-+\w]+)\s*$/
		    ? (defined $1 ? ($1, $2) : ($3, $4)) : ();
		next unless defined $x;
		# X declared in this function, not as a pointer
		my $before = substr($body, 0, $p);
		next unless $before =~ /(?:\bstruct\s+\w+|\b\w+)\s+(?:\w+\s*,\s*)*\b$x\s*(?:[;,=\[])/;
		# the statement or block of the if
		my $s = $q + 1;
		$s++ while substr($body, $s, 1) =~ /\s/;
		my $then;
		my $after;
		if (substr($body, $s, 1) eq "{") {
			my $z = balanced($body, $s);
			next if $z < 0;
			$then = substr($body, $s, $z - $s + 1);
			$after = substr($body, $z + 1);
		} else {
			my $z = index($body, ";", $s);
			next if $z < 0;
			$then = substr($body, $s, $z - $s + 1);
			$after = substr($body, $z + 1);
		}
		next unless $then =~ /&\s*$x\b(?!\s*(?:\.|->|\[))/;
		next unless $after =~ /\b$x\s*\.\s*$m\b(?!\s*=[^=])/;
		my $line = 1 + (substr($t, 0, $b + $p) =~ tr/\n//);
		print "$f:$line: if ($x.$m ... && ...) { ... &$x ... }, then $x.$m\n";
		$hits++;
	}
}
