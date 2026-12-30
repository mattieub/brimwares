#!/usr/brimbelle/bin/perl
# findnulstr.pl FILE...: the initializers of arrays (or of members of
# structures) by a string literal that begins with a NUL ("\0...",
# "\000..." or "\x00..."), outside static declarations: MIPSpro fills
# such an automatic array with zeros (brimbelle tools/mipspro, bug 5).
# Check each hit: a string literal passed to a function is right.
use strict; use warnings;
my $nul = qr/"\\(?:0{1,3}(?![0-7])|x0+(?![0-9a-fA-F]))/;
for my $f (@ARGV) {
	open my $h, '<', $f or die "$f: $!";
	while (my $l = <$h>) {
		next unless $l =~ /(?:=|\{|,)\s*$nul/ || $l =~ /^\s*$nul/;
		next if $l =~ /\bstatic\b/;
		print "$f:$.: $l";
	}
	close $h;
}
