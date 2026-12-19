#!/usr/bin/perl
# mkfti-xterm.pl: the xterm logo (mini.xterm: a red and orange serif X
# under a blue T) as a badge of the IRIX desktop, xterm.fti.
# The shapes follow icons/mini.xterm_32x32.xpm of xterm: column c and row r
# of that picture are x = 20 + 1.875 c and y = 92 - 2 r in the 100 x 100
# box of IconSmith (the logo stands on the generic mat, as a badge).
# Colors of IRIX: color(n) is a color of the base map (1 red, 4 blue),
# color(-(16a+b)) a 50/50 dither of a and b: -19 is orange (red, yellow).
# Convex polygons only (the GL of IRIX does not fill concave ones); each
# shape is drawn first grown by its outline width, in the outline color.
use strict;
use warnings;

my $out = shift || 'xterm.fti';
sub P { my ($c, $r) = @_; return [20 + 1.875 * $c, 92 - 2 * $r] }
sub box { my ($c0, $r0, $c1, $r1) = @_;
	return [P($c0, $r1), P($c1, $r1), P($c1, $r0), P($c0, $r0)] }

# the X: serifs and the two strokes, counterclockwise
my @x = (
	box(1, 0, 14, 3), box(20, 0, 30, 3),		# top serifs
	box(1, 26, 12, 29), box(19, 26, 31, 29),	# bottom serifs
	[P(20, 26), P(27, 26), P(14, 3), P(8, 3)],	# thick stroke \
	[P(5, 26), P(9, 26), P(25, 3), P(21, 3)],	# thin stroke /
);
# the T: bar, its two drops, stem and foot
my @t = (
	box(4, 3, 28, 5.5), box(3, 3, 6, 10), box(26, 3, 29, 10),
	box(14, 3, 18, 26), box(10, 24, 22, 26),
);

# grow a counterclockwise convex polygon by d
sub grow {
	my ($p, $d) = @_;
	my $n = @$p;
	my @l;
	for my $i (0 .. $n - 1) {
		my ($a, $b) = ($p->[$i], $p->[($i + 1) % $n]);
		my ($dx, $dy) = ($b->[0] - $a->[0], $b->[1] - $a->[1]);
		my $len = sqrt($dx * $dx + $dy * $dy);
		my ($nx, $ny) = ($dy / $len, -$dx / $len);	# outward normal
		push @l, [[$a->[0] + $nx * $d, $a->[1] + $ny * $d], [$dx, $dy]];
	}
	my @q;
	for my $i (0 .. $n - 1) {
		my ($p1, $d1) = @{$l[$i - 1]};
		my ($p2, $d2) = @{$l[$i]};
		my $den = $d1->[0] * $d2->[1] - $d1->[1] * $d2->[0];
		my $t = (($p2->[0] - $p1->[0]) * $d2->[1]
		    - ($p2->[1] - $p1->[1]) * $d2->[0]) / $den;
		push @q, [$p1->[0] + $t * $d1->[0], $p1->[1] + $t * $d1->[1]];
	}
	return \@q;
}
sub ccw { my $p = shift; my $s = 0;
	for my $i (0 .. $#$p) { my ($a, $b) = ($p->[$i], $p->[($i + 1) % @$p]);
		$s += $a->[0] * $b->[1] - $b->[0] * $a->[1] }
	die "clockwise polygon\n" if $s <= 0 }
ccw($_) for @x, @t;

open my $f, '>', $out or die "$out: $!\n";
my $o = '';
sub poly { my ($name, $color, $p) = @_;
	$o .= "#\t$name\n" if $name;
	$o .= "\t\tcolor($color);\n" if defined $color;
	$o .= "\t\tbgnpolygon();\n";
	$o .= sprintf "\t\t\tvertex(%.2f, %.2f);\n", @$_ for @$p;
	$o .= "\t\tendpolygon();\n\n" }

$o .= "#\txterm - application badge (the logo of xterm, made by mkfti-xterm.pl)\n\n";
poly('Ombre', 'shadowcolor', [[24, 33], [80, 33], [88, 38], [32, 38]]);
my $first;
$first = 1; poly($first-- > 0 ? 'X - bord' : '', $first == 0 ? 1 : undef, grow($_, 1.0)) for @x;
$first = 1; poly($first-- > 0 ? 'X' : '', $first == 0 ? -19 : undef, $_) for @x;
$first = 1; poly($first-- > 0 ? 'T - bord' : '', $first == 0 ? 'outlinecolor' : undef, grow($_, 0.8)) for @t;
$first = 1; poly($first-- > 0 ? 'T' : '', $first == 0 ? 4 : undef, $_) for @t;
print $f $o;
close $f or die "$out: $!\n";
