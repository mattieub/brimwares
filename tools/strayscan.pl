# scan.pl STAGE OKFILE < FILES: print the files of the list that name
# /usr/nekoware or /usr/local, as strings -a | egrep -v '^ld32::' would
# find them: in a run of 4 printable characters or more that does not
# begin with ld32:: (ld32 records its command line in each binary).
# OKFILE: egrep regexes of paths below STAGE to leave out (PRODUCT.stray).
use strict;
my ($s, $a) = @ARGV;
open(my $A, '<', $a) or die "$a: $!\n";
my @ok;
while (<$A>) { chomp; push @ok, qr/$_/ if length; }
close $A;
FILE: while (my $f = <STDIN>) {
	chomp $f;
	(my $r = $f) =~ s|^\Q$s\E/||;
	for my $re (@ok) { next FILE if $r =~ $re; }
	open(my $F, '<:raw', $f) or die "$f: $!\n";
	my $d = do { local $/; <$F> };
	close $F;
	next if index($d, '/usr/local') < 0 && index($d, '/usr/nekoware') < 0;
	while ($d =~ /([\040-\176\t]{4,})/g) {
		my $x = $1;
		next if $x =~ /^ld32::/;
		if ($x =~ m{/usr/nekoware|/usr/local}) { print "$f\n"; last; }
	}
}
