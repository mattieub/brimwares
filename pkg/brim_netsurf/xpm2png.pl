#!/usr/bin/perl
# xpm2png.pl IN.xpm OUT.png: write an XPM picture again as an RGBA PNG.
# brim_netsurf: brim_gdk_pixbuf has no XPM loader (off, as upstream), and
# the GTK frontend compiles its window icon, netsurf.xpm, into a GResource
# through gdk-pixbuf (glib-compile-resources, preprocess="to-pixdata").
# Colours: #RGB, #RRGGBB, #RRRRGGGGBBBB, None, black, white, grayN/greyN.
use strict;
use warnings;
use Compress::Zlib;

my ($in, $out) = @ARGV;
die "usage: xpm2png.pl IN.xpm OUT.png\n" unless defined $out;
open my $f, '<', $in or die "$in: $!\n";
my @s;
while (<$f>) {
	next if m{^\s*/\*.*\*/\s*$};
	push @s, $1 while /"((?:[^"\\]|\\.)*)"/g;
}
close $f;
my ($w, $h, $nc, $cpp) = split ' ', shift @s;
die "$in: not an XPM picture\n" unless defined $cpp && $cpp > 0;
my %col;
for (1 .. $nc) {
	my $l = shift @s;
	die "$in: missing colours\n" unless defined $l;
	my $k = substr($l, 0, $cpp);
	my ($c) = substr($l, $cpp) =~ /(?:^|\s)c\s+(\S+)/
		or die "$in: no c colour in \"$l\"\n";
	my @p;
	if (lc $c eq 'none') {
		@p = (0, 0, 0, 0);
	} elsif (lc $c eq 'black') {
		@p = (0, 0, 0, 255);
	} elsif (lc $c eq 'white') {
		@p = (255, 255, 255, 255);
	} elsif ($c =~ /^gr[ae]y(\d+)$/i && $1 <= 100) {
		my $v = int($1 * 255 / 100 + 0.5);
		@p = ($v, $v, $v, 255);
	} elsif ($c =~ /^#([0-9a-f]+)$/i && length($1) % 3 == 0) {
		my $n = length($1) / 3;
		@p = map {
			my $x = hex substr($1, $_ * $n, $n);
			int($x * 255 / (16 ** $n - 1) + 0.5)
		} 0 .. 2;
		push @p, 255;
	} else {
		die "$in: unknown colour $c\n";
	}
	$col{$k} = pack 'C4', @p;
}
my $raw = '';
for my $y (1 .. $h) {
	my $l = shift @s;
	die "$in: row $y missing or short\n"
		unless defined $l && length($l) >= $w * $cpp;
	$raw .= "\0";
	for my $x (0 .. $w - 1) {
		my $k = substr($l, $x * $cpp, $cpp);
		die "$in: pixel \"$k\" has no colour\n" unless exists $col{$k};
		$raw .= $col{$k};
	}
}
sub chunk {
	my ($t, $d) = @_;
	return pack('N', length $d) . $t . $d . pack('N', crc32($t . $d));
}
open my $o, '>', $out or die "$out: $!\n";
binmode $o;
print $o "\x89PNG\r\n\x1a\n", chunk('IHDR', pack('N2C5', $w, $h, 8, 6, 0, 0, 0)),
	chunk('IDAT', compress($raw, 9)), chunk('IEND', '');
close $o or die "$out: $!\n";
