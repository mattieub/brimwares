# mkfti.pl: the badge of MuPDF for the IRIX desktop (mupdf.fti), drawn
# after the icon of MuPDF (docs/logo/mupdf-icon.svg, 48 x 48): its orange
# beast with horns, ears, a tail and four legs, holding a white page with
# a cut corner, three lines, two eyes, the muzzle and its nostrils; a
# black outline around the beast. Convex polygons only (the IRIX GL does
# not fill the concave ones): the beast is cut into convex pieces, each
# drawn first in black and wider (its outline), then in orange; the
# curves of the SVG are sampled. IconSmith box 100 x 100, y up, the badge
# above the mat, about 58 units wide, centred on (50, 63).
# color(n): base palette; color(-(16a+b)): 50/50 dither of a and b.
# (After mkfti.pl of brim_abiword.)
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

# the orange of the icon (#fd8f2f to #fd4d07): red 1 and yellow 3; its
# nostrils (#ff610f), darker: red 1 and olive 11; the cream of the page
# (#fceab6): white 7 and yellow 3
my $orange = -(16 * 1 + 3);
my $nostril = -(16 * 1 + 11);
my $cream = -(16 * 3 + 7);

# the pieces of the beast, in units of the SVG (y down)
my @pieces = (
	["body", [12.4, 3.924], [40.53, 3.924], [40.53, 37.245], [39.8, 39.6],
		[37.648, 40.159], [12.4, 40.159]],
	["left horn", [10.156, 1.71], [12.06, 2.81], [12.4, 3.924], [12.4, 6.85],
		[10.845, 6.85], [8.342, 4.007], [7.987, 2.68], [8.38, 1.774], [9.21, 1.41]],
	["left horn, top", [12.06, 2.81], [18.477, 3.924], [12.4, 3.924]],
	["right horn", [40.92, 2.805], [42.764, 1.709], [43.71, 1.414], [44.54, 1.777],
		[44.93, 2.677], [44.578, 3.995], [41.688, 7.115], [40.53, 7.115], [40.53, 3.924]],
	["right horn, top", [34.43, 3.924], [40.92, 2.805], [40.53, 3.924]],
	["left ear", [12.4, 7.0], [12.4, 12.583], [11.535, 13.018], [8.125, 13.6],
		[4.907, 12.655], [5.4, 11.0], [6.477, 9.684], [7.8, 8.3], [9.273, 7.648], [11.22, 7.116]],
	["right ear", [40.53, 7.0], [41.688, 7.115], [43.635, 7.648], [45.2, 8.5],
		[46.43, 9.684], [47.4, 11.0], [48.0, 12.655], [44.68, 13.6], [41.361, 13.018],
		[40.53, 12.595]],
	# the haunch: the curve from the tail up to the body, sampled
	["haunch 1", [12.381, 18.437], [12.4, 18.437], [12.4, 23.212], [10.115, 23.212]],
	["haunch 2", [10.115, 23.212], [12.4, 23.212], [12.4, 27.178], [6.34, 27.178]],
	["haunch 3", [6.34, 27.178], [12.4, 27.178], [12.4, 31.254], [2.764, 31.254]],
	["haunch 4", [2.764, 31.254], [4.88, 31.254], [4.88, 32.636], [2.5, 36.289],
		[1.097, 36.362]],
	["haunch 5", [4.88, 31.254], [12.4, 31.254], [12.4, 40.159], [4.88, 40.159]],
	["tail", [1.097, 36.362], [2.5, 36.289], [3.4, 37.4], [3.711, 39.378], [3.2, 41.4],
		[1.955, 42.893], [0.7, 41.4], [0.0155, 39.3], [0.2, 37.5]],
	["left legs", [4.88, 40.159], [14.462, 40.159], [14.462, 45.554], [14.15, 46.3],
		[13.409, 46.594], [5.935, 46.594], [5.2, 46.3], [4.882, 45.554]],
	["right legs", [22.469, 40.159], [32.024, 40.159], [32.024, 45.554], [31.7, 46.3],
		[30.984, 46.594], [23.521, 46.594], [22.8, 46.3], [22.469, 45.554]],
	# between the legs: above the arch, sampled
	["belly 1", [14.462, 40.159], [15.71, 40.159], [15.71, 43.01], [14.462, 45.554]],
	["belly 2", [15.71, 40.159], [18.466, 40.159], [18.466, 42.17], [15.71, 43.01]],
	["belly 3", [18.466, 40.159], [21.22, 40.159], [21.22, 43.02], [18.466, 42.17]],
	["belly 4", [21.22, 40.159], [22.469, 40.159], [22.469, 45.554], [21.22, 43.02]],
);
# the toes: the black line between the two of each pair
my @toes = (
	["left toes", [9.091, 44.2], [10.253, 44.2], [10.253, 46.7], [9.091, 46.7]],
	["right toes", [26.665, 44.2], [27.827, 44.2], [27.827, 46.7], [26.665, 46.7]],
);
my @page = ([15.272, 6.62], [29.895, 6.62], [37.672, 15.026], [37.672, 37.293], [15.272, 37.293]);
my @muzzle = ([15.272, 27.242], [20.6, 26.35], [26.46, 25.936], [32.4, 26.4],
	[37.672, 27.073], [37.672, 37.293], [15.272, 37.293]);
my @lines = (
	[[18.816, 10.805], [29.254, 10.805], [29.254, 12.123], [18.816, 12.123]],
	[[18.816, 16.369], [34.104, 16.369], [34.104, 17.687], [18.816, 17.687]],
	[[18.816, 21.932], [34.128, 21.932], [34.128, 23.262], [18.816, 23.262]],
);

# a point of the SVG in the badge
sub sv { my ($x, $y) = @_; return [50 + ($x - 24) * $s, 63 - ($y - 24) * $s] }
sub ell { my ($cx, $cy, $rx, $ry) = @_; return map { sv(@$_) } ellipse($cx, $cy, $rx, $ry, 24) }

push @out, "#\tMuPDF - application badge (made after the MuPDF icon by mkfti.pl)", "";
poly("shadow", "shadowcolor", ellipse(50, 31, 28, 5));
for (@pieces) {
	my ($name, @p) = @$_;
	poly("$name - outline", 0, grow(0.9, map { sv(@$_) } @p));
}
for (@pieces) {
	my ($name, @p) = @$_;
	poly($name, $orange, map { sv(@$_) } @p);
}
for (@toes) {
	my ($name, @p) = @$_;
	poly($name, 0, map { sv(@$_) } @p);
}
poly("page", 7, map { sv(@$_) } @page);
poly("muzzle", $cream, map { sv(@$_) } @muzzle);
poly("line $_", $cream, map { sv(@$_) } @{$lines[$_ - 1]}) for 1 .. 3;
poly("left eye", $orange, ell(22.396, 16.961, 1.657, 2.141));
poly("right eye", $orange, ell(30.536, 16.961, 1.657, 2.141));
poly("left nostril", $nostril, ell(20.848, 31.62, 2.322, 3.096));
poly("right nostril", $nostril, ell(32.096, 31.62, 2.322, 3.096));

open my $f, '>', $ARGV[0] || 'mupdf.fti' or die;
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
