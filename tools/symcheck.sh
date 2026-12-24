#!/bin/sh
# symcheck.sh STAGE [LIBDIR ...]: list the dynamic symbols that an ELF
# file of the stage needs (undefined, not weak) and that none of the
# libraries it needs, directly or not, defines. A function called without
# its declaration links into a shared library all the same, and rld
# refuses the program only when it starts ("unresolvable symbol").
# The libraries are looked for in the lib32 of the stage, then in the
# LIBDIRs (an overlay), then in /usr/brimbelle/lib32, /usr/lib32, /lib32.
# Prints "file: symbol" lines; exits 1 if there is any.
exec perl -we '
use strict;
my $nm = "/usr/brimbelle/gcc-4.7/bin/nm";
my ($stage, @dirs) = @ARGV;
my $B = "/usr/brimbelle";
@dirs = ("$stage$B/lib32", @dirs, "$B/lib32", "/usr/lib32", "/lib32");
my (%needed, %def, $bad);
sub needed {
	my $f = shift;
	return @{$needed{$f}} if $needed{$f};
	my @n;
	open my $p, "-|", "elfdump", "-L", $f or die "elfdump $f: $!";
	while (my $x = <$p>) { my @c = split " ", $x; push @n, $c[2] if $x =~ /\bNEEDED\b/ }
	close $p;
	$needed{$f} = \@n;
	return @n;
}
sub find_lib {
	my $n = shift;
	return $n if $n =~ m{^/} && -e $n;
	for my $d (@dirs) { return "$d/$n" if -e "$d/$n" }
	return;
}
sub defined_in {
	my $l = shift;
	unless ($def{$l}) {
		my %s;
		open my $p, "-|", $nm, "-D", "--defined-only", $l or die "nm $l: $!";
		while (my $x = <$p>) { my @c = split " ", $x; $s{$c[-1]} = 1 if @c >= 3 }
		close $p;
		$def{$l} = \%s;
	}
	return $def{$l};
}
open my $find, "-|", "find", $stage, "-type", "f", "-print" or die;
my @files = sort map { chomp(my $x = $_); $x } <$find>;
for my $f (@files) {
	open my $fh, "<", $f or next;
	my $magic = "";
	read $fh, $magic, 4;
	close $fh;
	next unless $magic eq "\177ELF";
	# the closure of the needed libraries
	my (%seen, @libs);
	my @todo = needed($f);
	while (@todo) {
		my $n = shift @todo;
		next if $seen{$n}++;
		my $l = find_lib($n);
		unless ($l) { print "$f: library $n not found\n"; $bad = 1; next }
		push @libs, $l;
		push @todo, needed($l);
	}
	open my $p, "-|", $nm, "-D", "--undefined-only", $f or die;
	while (my $x = <$p>) {
		my @c = split " ", $x;
		next unless @c == 2 && $c[0] eq "U";
		next if grep { defined_in($_)->{$c[1]} } @libs;
		print "$f: $c[1]\n";
		$bad = 1;
	}
	close $p;
}
exit($bad ? 1 : 0);
' "$@"
