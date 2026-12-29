# imgcmp.pl: the test images of mtptest.sh (brim_mtpaint), as PPM files.
#   imgcmp.pl gen W H OUT.ppm     an RGB image whose three bytes differ in
#                                 each pixel (a swap of red and blue, or of
#                                 the bytes, shows)
#   imgcmp.pl gen64 W H OUT.ppm   an image of 64 colours (for GIF and XPM)
#   imgcmp.pl cmp A.ppm B.ppm [MAX [MEAN]]
#                                 compare the pixels: "same", or the largest
#                                 and the mean difference of a byte; exit 1
#                                 beyond MAX (default 0) or MEAN
#   imgcmp.pl size FILE.ppm       its size and its number of colours
#   imgcmp.pl find BIG.ppm SMALL.ppm
#                                 look for SMALL in BIG (a screen shot): its
#                                 place and how many pixels are the same;
#                                 exit 1 if not found
# Reads P6 and P3, maxval 255.
use strict;
use warnings;

sub readppm {
	my $f = shift;
	open my $h, '<', $f or die "$f: $!\n";
	binmode $h;
	local $/;
	my $d = <$h>;
	close $h;
	my ($p, @t) = (0);
	while (@t < 4) {
		die "$f: short header\n" if $p >= length $d;
		my $c = substr($d, $p, 1);
		if ($c eq '#') {
			my $e = index($d, "\n", $p);
			$p = $e < 0 ? length $d : $e + 1;
		} elsif ($c =~ /\s/) {
			$p++;
		} else {
			substr($d, $p, 32) =~ /^([^\s#]+)/;
			push @t, $1;
			$p += length $1;
		}
	}
	my ($m, $w, $hh, $max) = @t;
	die "$f: $m, maxval $max: not P6 or P3 of 255\n" unless ($m eq 'P6' || $m eq 'P3') && $max == 255;
	my @px;
	if ($m eq 'P6') {
		@px = unpack('C*', substr($d, $p + 1, $w * $hh * 3));
	} else {
		my $r = substr($d, $p);
		$r =~ s/#[^\n]*//g;
		@px = split ' ', $r;
	}
	die "$f: " . scalar(@px) . " bytes for $w x $hh\n" unless @px == $w * $hh * 3;
	return { w => $w, h => $hh, px => \@px };
}

sub writeppm {
	my ($f, $w, $h, $fn) = @_;
	open my $o, '>', $f or die "$f: $!\n";
	binmode $o;
	print $o "P6\n$w $h\n255\n";
	for my $y (0 .. $h - 1) {
		print $o pack('C*', map { $fn->($_, $y) } 0 .. $w - 1);
	}
	close $o or die "$f: $!\n";
}

my $op = shift @ARGV || '';
if ($op eq 'gen') {
	my ($w, $h, $f) = @ARGV;
	writeppm($f, $w, $h, sub { my ($x, $y) = @_;
		(($x * 4 + 1) & 255, ($y * 6 + 2) & 255, ($x * 3 + $y * 5 + 40) & 255) });
} elsif ($op eq 'gen64') {
	my ($w, $h, $f) = @ARGV;
	writeppm($f, $w, $h, sub { my ($x, $y) = @_;
		(int($x / 4) % 4 * 85, int($y / 4) % 4 * 85, int(($x + $y) / 6) % 4 * 85) });
} elsif ($op eq 'cmp') {
	my ($fa, $fb, $max, $mean) = @ARGV;
	$max = 0 unless defined $max;
	my ($a, $b) = (readppm($fa), readppm($fb));
	if ($a->{w} != $b->{w} || $a->{h} != $b->{h}) {
		print "size $a->{w} x $a->{h} against $b->{w} x $b->{h}\n";
		exit 1;
	}
	my ($big, $sum) = (0, 0);
	my ($pa, $pb) = ($a->{px}, $b->{px});
	for my $i (0 .. $#$pa) {
		my $d = abs($pa->[$i] - $pb->[$i]);
		$big = $d if $d > $big;
		$sum += $d;
	}
	my $avg = $sum / @$pa;
	if ($big == 0) { print "same\n"; exit 0 }
	printf "largest difference %d, mean %.2f\n", $big, $avg;
	exit(($big > $max || (defined $mean && $avg > $mean)) ? 1 : 0);
} elsif ($op eq "size") {
	my $i = readppm($ARGV[0]);
	my ($p, %c) = ($i->{px});
	$c{join(",", @$p[$_ * 3 .. $_ * 3 + 2])} = 1 for 0 .. $#$p / 3;
	printf "%d x %d, %d colours\n", $i->{w}, $i->{h}, scalar keys %c;
} elsif ($op eq "find") {
	my ($big, $small) = (readppm($ARGV[0]), readppm($ARGV[1]));
	my ($W, $w, $h) = ($big->{w}, $small->{w}, $small->{h});
	my ($B, $s) = ($big->{px}, $small->{px});
	# the first 8 pixels of the first row of SMALL, exactly
	my $key = join(',', @$s[0 .. 23]);
	for my $y (0 .. $big->{h} - $h) {
		for my $x (0 .. $W - $w) {
			my $o = 3 * ($y * $W + $x);
			next unless join(',', @$B[$o .. $o + 23]) eq $key;
			my $same = 0;
			for my $j (0 .. $h - 1) {
				for my $i (0 .. $w - 1) {
					my ($ob, $os) = (3 * (($y + $j) * $W + $x + $i), 3 * ($j * $w + $i));
					$same++ if $B->[$ob] == $s->[$os] && $B->[$ob + 1] == $s->[$os + 1]
						&& $B->[$ob + 2] == $s->[$os + 2];
				}
			}
			printf "found at %d,%d: %d of %d pixels the same\n", $x, $y, $same, $w * $h;
			exit($same == $w * $h ? 0 : 1);
		}
	}
	print "not found\n";
	exit 1;
} else {
	die "usage: imgcmp.pl gen|gen64|cmp|find ...\n";
}
