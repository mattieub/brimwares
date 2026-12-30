#!/usr/brimbelle/bin/perl
# findnulauto.pl FILE...: the strings that begin with NUL ("\0", "\x00",
# "\000") and initialize an automatic object, the real cases of bug 5 of
# README (the array gets only zeros), among the candidates that
# findnulstr.pl lists. Prints
#   ARRAY  file:line  for  char a[] = "\0..." in a function, not static
#   INIT   file:line  for a string in the { } initializer of a non-static
#                     object in a function: check the member, a char x[N]
#                     is hit, a const char * is right
# Strings passed to a function, file-scope and static objects are right
# and left out.
use strict;
for my $f (@ARGV) {
	open my $fh, "<", $f or next;
	local $/;
	my $t = <$fh>;
	close $fh;
	# comments, character constants and preprocessor lines out, newlines
	# kept; in one pass, as a string may hold // or /* and a character '"'
	$t =~ s{("(?:\\.|[^"\\\n])*")|'(?:\\.|[^'\\\n])*'|/\*.*?\*/|//[^\n]*}{
		defined $1 ? $1 : $& =~ /^'/ ? "'c'" : do { (my $x = $&) =~ tr/\n//cd; $x }
	}gse;
	$t =~ s{^[ \t]*#(?:\\\n|[^\n])*}{ (my $x = $&) =~ tr/\n//cd; $x }gme;
	my $line = 1;
	my @stack;		# brace kinds: func, block, init, agg
	my $stmt = "";		# text of the statement so far
	my $paren = 0;
	my ($last, $last2) = ("", "");	# last significant tokens
	pos($t) = 0;
	while ($t =~ /\G(\n|"(?:\\.|[^"\\\n])*"|[{}();=,]|\s+|[^\s{}();=,"]+)/gc) {
		my $tok = $1;
		if ($tok eq "\n") { $line++; $stmt .= " "; next }
		if ($tok =~ /^\s+$/) { $stmt .= " "; next }
		my $infunc = grep { $_ eq "func" } @stack;
		my $top = @stack ? $stack[-1] : "";
		if ($tok =~ /^"/) {
			if ($infunc && $tok =~ /^"(?:\\0|\\x0*0(?![0-9a-fA-F])|\\x00|\\000)/) {
				my $s = $stmt;
				$s =~ s/^\s+//;
				my $kind = "";
				if ($s =~ /^(?:\w+\s+)*static\b/) {
					$kind = "";
				} elsif ($top eq "init") {
					$kind = "INIT";
				} elsif ($paren > 0) {
					$kind = "";
				} elsif ($s =~ /\[[^\]]*\]\s*=\s*$/) {
					$kind = "ARRAY";
				}
				print "$kind\t$f:$line\t", substr($s, 0, 90), "\n" if $kind;
			}
			$stmt .= $tok;
			($last2, $last) = ($last, $tok);
			next;
		}
		if ($tok eq "{") {
			my $kind;
			if ($last =~ /^(struct|union|enum)$/ || $last2 =~ /^(struct|union|enum)$/) {
				$kind = "agg";
			} elsif (!@stack && $last eq ")") {
				$kind = "func";
			} elsif ($last eq "=" || (($last eq "," || $last eq "{") && $top eq "init")) {
				$kind = "init";
			} else {
				$kind = "block";
			}
			push @stack, $kind;
			if ($kind eq "init" || $kind eq "agg") { $stmt .= "{" } else { $stmt = "" }
			($last2, $last) = ($last, "{");
			next;
		}
		if ($tok eq "}") {
			my $k = pop @stack;
			if (defined $k && ($k eq "init" || $k eq "agg")) { $stmt .= "}" } else { $stmt = "" }
			($last2, $last) = ($last, "}");
			next;
		}
		if ($tok eq "(") { $paren++ }
		if ($tok eq ")") { $paren-- if $paren > 0 }
		if ($tok eq ";" && $top ne "init" && $top ne "agg") {
			$stmt = "";
			$paren = 0;
			($last2, $last) = ($last, ";");
			next;
		}
		$stmt .= $tok;
		($last2, $last) = ($last, $tok);
	}
}
