# mkfti.pl: the badge of AbiWord for the IRIX desktop (abiword.fti), drawn
# after the icon of AbiWord (icons/hicolor_apps_48x48_abiword.png, 48 x 48
# pixels): its blue A, a thick left leg, a thin right leg and a stroke
# that rises from the foot of the left leg towards the right one, with a
# light edge on the left of the top, and a black outline. Convex polygons
# only (the IRIX GL does not fill the concave ones): the A is cut into
# convex pieces, each drawn first in black and wider (its outline), then
# in blue. IconSmith box 100 x 100, y up, the badge above the mat, about
# 52 units wide, centred on (50, 63).
# color(n): base palette; color(-(16a+b)): 50/50 dither of a and b.
# (After mkfti.pl of brim_mtpaint.)
use strict;
use warnings;
use POSIX qw(floor);

my $PI = 4 * atan2(1, 1);
my @out;
sub poly {
	my ($name, $color, @p) = @_;
	push @out, "#\t$name", "\t\tcolor($color);", "\t\tbgnpolygon();";
	push @out, sprintf("\t\t\tvertex(%.2f, %.2f);", @$_) for @p;
	push @out, "\t\tendpolygon();", "";
}
sub ellipse {
	my ($cx, $cy, $rx, $ry, $n) = @_;
	$n ||= 48;
	return map { [$cx + $rx * cos(2 * $PI * $_ / $n), $cy + $ry * sin(2 * $PI * $_ / $n)] } 0 .. $n - 1;
}
# a point of the icon (48 x 48 pixels, y down) in the badge
my $s = 1.2;
sub px { my ($x, $y) = @_; return [50 + ($x - 24) * $s, 63 - ($y - 23.5) * $s] }
# a convex polygon (badge units) grown by d: each edge moved out by d,
# the new corners where the moved edges meet; a sharp corner, whose new
# point would be more than 2d away, cut (bevel) instead
sub grow {
	my ($d, @p) = @_;
	my $n = @p;
	# the orientation of the polygon (shoelace)
	my $area = 0;
	for my $i (0 .. $n - 1) {
		my ($a, $b) = ($p[$i], $p[($i + 1) % $n]);
		$area += $a->[0] * $b->[1] - $b->[0] * $a->[1];
	}
	my $sg = $area > 0 ? 1 : -1;
	my @lines;
	for my $i (0 .. $n - 1) {
		my ($a, $b) = ($p[$i], $p[($i + 1) % $n]);
		my ($dx, $dy) = ($b->[0] - $a->[0], $b->[1] - $a->[1]);
		my $l = sqrt($dx * $dx + $dy * $dy);
		# outward normal: right of the edge for a counter-clockwise polygon
		my ($nx, $ny) = ($sg * $dy / $l, -$sg * $dx / $l);
		push @lines, [[$a->[0] + $d * $nx, $a->[1] + $d * $ny], [$dx, $dy], [$nx, $ny]];
	}
	my @q;
	for my $i (0 .. $n - 1) {
		my ($l1, $l2) = ($lines[$i - 1], $lines[$i]);
		my ($p1, $d1, $n1, $p2, $d2, $n2) = (@$l1, @$l2);
		my $v = $p[$i];
		my $den = $d1->[0] * $d2->[1] - $d1->[1] * $d2->[0];
		if (abs($den) < 1e-9) { push @q, $p2; next; }
		my $t = (($p2->[0] - $p1->[0]) * $d2->[1] - ($p2->[1] - $p1->[1]) * $d2->[0]) / $den;
		my $m = [$p1->[0] + $t * $d1->[0], $p1->[1] + $t * $d1->[1]];
		if (($m->[0] - $v->[0]) ** 2 + ($m->[1] - $v->[1]) ** 2 > 4 * $d * $d) {
			push @q, [$v->[0] + $d * $n1->[0], $v->[1] + $d * $n1->[1]],
				[$v->[0] + $d * $n2->[0], $v->[1] + $d * $n2->[1]];
			next;
		}
		push @q, $m;
	}
	return @q;
}

# the blue of the icon (#598bc9 at the middle): blue-grey 12 and
# blue-green 14; its light edge (#c8daec): 12 and white
my $blue = -(16 * 12 + 14);
my $light = -(16 * 12 + 7);

# the pieces of the A, in pixels of the icon (y down)
my @pieces = (
	["top", [21.6, 0.6], [24.8, 0.6], [26.8, 2], [29.5, 5], [31.3, 8], [32.3, 10.5],
		[13.3, 10.5], [14.8, 7.5], [17.3, 4.6], [19.6, 2.3]],
	["left leg 1", [13.3, 10.5], [22.5, 10.5], [17, 17], [10.3, 17]],
	["left leg 2", [10.3, 17], [17, 17], [13.5, 24], [7, 24]],
	["left leg 3", [7, 24], [13.5, 24], [10.5, 31], [4.6, 31]],
	["left leg 4", [4.6, 31], [10.5, 31], [10, 37.5], [2.9, 37.5]],
	["foot", [2.9, 37.5], [10, 37.5], [9, 44.8], [4.2, 44.8], [2.5, 42.5], [2.1, 40]],
	["stroke", [10, 37.5], [33, 28.8], [34.6, 29.4], [34, 30.6], [9, 44.8]],
	["right leg 1", [22.5, 10.5], [32.3, 10.5], [35, 17], [28.5, 17]],
	["right leg 2", [28.5, 17], [35, 17], [38.5, 24], [32.8, 24]],
	["right leg 3", [32.8, 24], [38.5, 24], [41, 31], [36.3, 31]],
	["right leg 4", [36.3, 31], [41, 31], [43.3, 38], [40, 38]],
	["right leg 5", [40, 38], [43.3, 38], [44.9, 44.8], [43, 44.8]],
);
# the light edge: inside the outer edge of the top and of the left leg
my @edges = (
	["light edge, top left", [21.6, 1.4], [23.2, 1.4], [19.4, 4.2], [18.3, 4.4], [20.1, 2.6]],
	["light edge, top right", [23.2, 1.4], [24.6, 1.4], [26.4, 2.8], [28.2, 5.4], [27.2, 5.4]],
	["light edge, left 1", [18.3, 4.4], [19.4, 4.2], [15.6, 9.4], [14.6, 9.4], [16.2, 6.8]],
	["light edge, left 2", [14.6, 9.4], [15.6, 9.4], [12.2, 17], [11.2, 17]],
	["light edge, left 3", [11.2, 17], [12.2, 17], [9.4, 23.8], [8.4, 23.8]],
);

push @out, "#\tAbiWord - application badge (made after the AbiWord icon by mkfti.pl)", "";
poly("shadow", "shadowcolor", ellipse(50, 31, 28, 5));
for (@pieces) {
	my ($name, @p) = @$_;
	poly("$name - outline", 0, grow(0.9, map { px(@$_) } @p));
}
for (@pieces) {
	my ($name, @p) = @$_;
	poly($name, $blue, map { px(@$_) } @p);
}
for (@edges) {
	my ($name, @p) = @$_;
	poly($name, $light, map { px(@$_) } @p);
}

open my $f, '>', $ARGV[0] || 'abiword.fti' or die;
print $f join("\n", @out), "\n";
close $f;
# preview (PNG, 4 pixels a unit) if asked: mkfti.pl OUT.fti PREVIEW.png
exit unless $ARGV[1];
require Compress::Zlib;
my %pal = (0 => [0,0,0], 1 => [255,0,0], 2 => [0,255,0], 3 => [255,255,0],
	4 => [0,0,255], 5 => [255,0,255], 6 => [0,255,255], 7 => [255,255,255],
	8 => [85,85,85], 9 => [198,113,113], 10 => [113,198,113], 11 => [142,142,56],
	12 => [113,113,198], 13 => [142,56,142], 14 => [56,142,142], 15 => [170,170,170],
	shadowcolor => [60,60,60], outlinecolor => [0,0,0]);
my $S = 4; my $N = 100 * $S;
my @img = map { [ (190) x (3 * $N) ] } 0 .. $N - 1;
# the mat (generic executable), as a grey parallelogram
my @polys;
my ($col, @pts);
for (@out) {
	if (/color\((\S+)\)/) { $col = $1; @pts = (); }
	elsif (/vertex\(([-\d.]+), ([-\d.]+)\)/) { push @pts, [$1, $2]; }
	elsif (/endpolygon/) { push @polys, [$col, [@pts]]; }
}
unshift @polys, ['15', [[10, 30], [60, 15], [90, 30], [40, 45]]];
for my $p (@polys) {
	my ($c, $v) = @$p;
	my ($ca, $cb) = $c =~ /^-(\d+)$/ ? (int($1 / 16), $1 % 16) : ($c, $c);
	for my $y (0 .. $N - 1) {
		my $uy = 100 - ($y + 0.5) / $S;
		my @x;
		for my $i (0 .. $#$v) {
			my ($p1, $p2) = ($v->[$i], $v->[($i + 1) % @$v]);
			next if ($p1->[1] > $uy) == ($p2->[1] > $uy);
			push @x, $p1->[0] + ($uy - $p1->[1]) * ($p2->[0] - $p1->[0]) / ($p2->[1] - $p1->[1]);
		}
		next unless @x >= 2;
		@x = sort { $a <=> $b } @x;
		for my $x (floor($x[0] * $S) .. floor($x[-1] * $S)) {
			next if $x < 0 || $x >= $N;
			my $rgb = [map { ($pal{$ca}[$_] + $pal{$cb}[$_]) / 2 } 0 .. 2];
			@{$img[$y]}[3 * $x .. 3 * $x + 2] = @$rgb;
		}
	}
}
my $raw = join '', map { "\0" . pack('C*', @$_) } @img;
sub chunk { my ($t, $d) = @_; pack('N', length $d) . $t . $d . pack('N', Compress::Zlib::crc32($t . $d)) }
open my $png, '>', $ARGV[1] or die; binmode $png;
print $png "\x89PNG\r\n\x1a\n", chunk('IHDR', pack('NNCCCCC', $N, $N, 8, 2, 0, 0, 0)),
	chunk('IDAT', Compress::Zlib::compress($raw)), chunk('IEND', '');
close $png;
