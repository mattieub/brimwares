# mkfti.pl: the badge of mtPaint for the IRIX desktop (mtpaint.fti), drawn
# after the icon of mtPaint (doc/mtpaint.png, 48 x 48 pixels): its three
# pencils, red, yellow and blue, each a black outline, a body with a
# light and a dark side, a cone of wood and a coloured lead. Convex
# polygons only (the IRIX GL does not fill the concave ones); IconSmith
# box 100 x 100, y up, the badge above the mat, about 55 units wide,
# centred on (50, 63).
# color(n): base palette; color(-(16a+b)): 50/50 dither of a and b.
# (After mkfti.pl of brim_audacious.)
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

# the colours of the pencils: main, light side, dark side
my %pencil = (
	red => [1, -(16 * 1 + 7), -(16 * 1 + 8)],
	yellow => [-(16 * 3 + 11), 3, 11],
	blue => [-(16 * 4 + 7), -(16 * 7 + 12), 4],
);
# the wood of the icon (#9eb985, sage): grey 15 and green 10, lighter
# with white, darker with grey 8
my @wood = (-(16 * 10 + 15), -(16 * 7 + 10), -(16 * 10 + 8));

push @out, "#\tmtPaint - application badge (made after the mtPaint icon by mkfti.pl)", "";
poly("ombre", "shadowcolor", ellipse(50, 31, 28, 5));
my @order = (["red", 2], ["yellow", 17], ["blue", 32]);
for (@order) {
	my ($name, $x) = @$_;
	my ($main, $light, $dark) = @{$pencil{$name}};
	my $tip = $x + 6.5;
	# the half width of the cone at y: 0 at the tip (y 1), 5.5 at y 12.5
	my $hw = 5.5 * (6.5 - 1) / 11.5;
	poly("$name - contour", 0, map { px(@$_) } [$tip, 0.3], [$x + 13.2, 12],
		[$x + 13.2, 43.3], [$x + 11.5, 45.4], [$x + 1.5, 45.4], [$x - 0.2, 43.3], [$x - 0.2, 12]);
	poly("$name - corps", $main, map { px(@$_) } [$x + 1, 12.5], [$x + 12, 12.5],
		[$x + 12, 43], [$x + 10.8, 44.5], [$x + 2.2, 44.5], [$x + 1, 43]);
	poly("$name - corps clair", $light, map { px(@$_) } [$x + 1, 12.5], [$x + 3, 12.5],
		[$x + 3, 44.5], [$x + 2.2, 44.5], [$x + 1, 43]);
	poly("$name - corps sombre", $dark, map { px(@$_) } [$x + 9.5, 12.5], [$x + 12, 12.5],
		[$x + 12, 43], [$x + 10.8, 44.5], [$x + 9.5, 44.5]);
	poly("$name - bois", $wood[0], map { px(@$_) } [$tip - $hw, 6.5], [$tip + $hw, 6.5],
		[$x + 12, 12.5], [$x + 1, 12.5]);
	poly("$name - bois clair", $wood[1], map { px(@$_) } [$tip - $hw, 6.5], [$tip - $hw + 1.1, 6.5],
		[$x + 3, 12.5], [$x + 1, 12.5]);
	poly("$name - bois sombre", $wood[2], map { px(@$_) } [$tip + $hw - 1.3, 6.5], [$tip + $hw, 6.5],
		[$x + 12, 12.5], [$x + 9.5, 12.5]);
	poly("$name - mine", $main, map { px(@$_) } [$tip, 1.3], [$tip + $hw, 6.5], [$tip - $hw, 6.5]);
}

open my $f, '>', $ARGV[0] || 'mtpaint.fti' or die;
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
