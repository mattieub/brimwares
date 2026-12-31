# mkfti.pl: the badge of Gnumeric for the IRIX desktop (gnumeric.fti),
# drawn after the icon of Gnumeric (icons/48x48/apps/
# org.gnumeric.gnumeric.png, 48 x 48 pixels): a sheet with a folded
# corner, its blue title row and its grid, and before it a red pie chart
# whose blue quarter stands out. Convex polygons only (the IRIX GL does
# not fill the concave ones): the pie is a half and a quarter of an
# ellipse; the outlines are the pieces drawn first, darker and wider.
# IconSmith box 100 x 100, y up, the badge above the mat, about 48 units
# wide, centred on (50, 63).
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

# a point of the icon (48 x 48 pixels, y down) in the badge: the icon
# spans x 7.5 to 47, y 2.5 to 46.5
my $s = 1.2;
sub px { my ($x, $y) = @_; return [50 + ($x - 27.2) * $s, 63 - ($y - 24.5) * $s] }
# a sector of an ellipse (degrees, counter-clockwise on the screen from
# the right, y down), with its centre
sub sector {
	my ($cx, $cy, $rx, $ry, $a0, $a1) = @_;
	my $n = int(($a1 - $a0) / 7.5) + 1;
	my @p = ([$cx, $cy]);
	for my $i (0 .. $n) {
		my $a = ($a0 + ($a1 - $a0) * $i / $n) * $PI / 180;
		push @p, [$cx + $rx * cos($a), $cy - $ry * sin($a)];
	}
	return @p;
}
# a line of the grid, w pixels wide
sub hline { my ($y, $x0, $x1, $w) = @_; return ([$x0, $y - $w / 2], [$x1, $y - $w / 2], [$x1, $y + $w / 2], [$x0, $y + $w / 2]) }
sub vline { my ($x, $y0, $y1, $w) = @_; return ([$x - $w / 2, $y0], [$x + $w / 2, $y0], [$x + $w / 2, $y1], [$x - $w / 2, $y1]) }

# the colours: the sheet white 7, its grid and border grey 15 and 8,
# the fold grey 15 and white; the title row (#a4c0dc) blue-grey 12 and
# white; the pie (#f46c6c) red 1 and white, its rim (#a30b08) red and
# black; the quarter (#6c97c8) 12 and blue-green 14, its rim (#224c89)
# blue 4 and black
my $grid = 15;
my $fold = -(16 * 15 + 7);
my $title = -(16 * 12 + 7);
my $red = -(16 * 1 + 7);
my $redrim = -(16 * 1 + 0);
my $blue = -(16 * 12 + 14);
my $bluerim = -(16 * 4 + 0);

my @sheet = ([7.5, 2.5], [42.5, 2.5], [42.5, 43.5], [7.5, 43.5]);
my @flap = ([32.5, 2.8], [41.6, 12.2], [34, 13]);
my @red = (
	["pie, left half", sector(32.8, 35.2, 11.5, 10.5, 90, 270)],
	["pie, lower right quarter", sector(32.8, 35.2, 11.5, 10.5, 270, 360)],
);
my @quarter = sector(35, 33.5, 12, 12, 0, 90);

push @out, "#\tGnumeric - application badge (made after the Gnumeric icon by mkfti.pl)", "";
poly("shadow", "shadowcolor", ellipse(50, 31, 28, 5));
poly("sheet - outline", 8, grow(0.8, map { px(@$_) } @sheet));
poly("sheet", 7, map { px(@$_) } @sheet);
poly("title row", $title, map { px(@$_) } [10, 8], [32, 8], [32, 12], [10, 12]);
# the grid: the columns, the rows (those under the pie shorter, as in
# the icon)
poly("column $_", $grid, map { px(@$_) } vline($_, 12, 38.4, 0.8)) for 10, 14, 19;
poly("column $_", $grid, map { px(@$_) } vline($_, 12, 20.4, 0.8)) for 24, 29, 34, 39;
poly("row $_", $grid, map { px(@$_) } hline($_, 10, 39.4, 0.8)) for 14, 17, 20;
poly("row $_", $grid, map { px(@$_) } hline($_, 10, 19.4, 0.8)) for 23, 26, 29, 32, 35, 38;
poly("fold - outline", 8, grow(0.5, map { px(@$_) } @flap));
poly("fold", $fold, map { px(@$_) } @flap);
for (@red) {
	my ($name, @p) = @$_;
	poly("$name - rim", $redrim, grow(0.9, map { px(@$_) } @p));
}
for (@red) {
	my ($name, @p) = @$_;
	poly($name, $red, map { px(@$_) } @p);
}
poly("quarter - rim", $bluerim, grow(0.9, map { px(@$_) } @quarter));
poly("quarter", $blue, map { px(@$_) } @quarter);

open my $f, '>', $ARGV[0] || 'gnumeric.fti' or die;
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
