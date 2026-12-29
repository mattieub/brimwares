# mkfti.pl: the badge of Audacious for the IRIX desktop (audacious.fti),
# drawn after the icon of Audacious (icons/hicolor/scalable/apps/
# audacious.svg, 96 x 96): a black disc, a light grey one inside, and the
# black "a" of the icon, made of convex pieces (its shoulder, its stem,
# its bowl, and the grey hole of the bowl). Convex polygons only (the
# IRIX GL does not fill the concave ones); IconSmith box 100 x 100, y up,
# the badge above the mat, 60 units wide, centred on (50, 63).
# color(n): base palette; color(-(16a+b)): 50/50 dither of a and b.
# (After mkfti.pl of brim_gnome_mplayer.)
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
# a point of the SVG (96 x 96, y down) in the badge
my $s = 30 / 48;
sub sv { my ($x, $y) = @_; return [50 + ($x - 48) * $s, 63 - ($y - 48) * $s] }
sub svg_ellipse {
	my ($cx, $cy, $rx, $ry, $n) = @_;
	my $c = sv($cx, $cy);
	return ellipse($c->[0], $c->[1], $rx * $s, $ry * $s, $n);
}

# the light grey of the icon (#d9d9d9): white and grey 15 (#aaaaaa)
my $grey = -(16 * 7 + 15);
push @out, "#\tAudacious - application badge (made after the Audacious icon by mkfti.pl)", "";
poly("ombre", "shadowcolor", ellipse(50, 31, 26, 5));
poly("disque noir", 0, svg_ellipse(48, 48, 48, 48));
poly("disque gris", $grey, svg_ellipse(48, 48, 36, 36));
# the "a"
poly("a - epaule", 0, map { sv(@$_) } [33.5, 36], [33.5, 33], [36, 29.7],
	[44, 28], [49, 27.7], [55, 28.6], [59, 30.5], [62, 33], [63.5, 36.5],
	[52.5, 38.5], [37, 38.5]);
poly("a - jambage", 0, map { sv(@$_) } [53, 36], [63.5, 36], [65.4, 59.5],
	[64.5, 63], [62, 65.3], [59, 65.9], [53, 65]);
poly("a - panse", 0, svg_ellipse(46, 55, 12.5, 11, 40));
poly("a - trou", $grey, svg_ellipse(47.6, 53.6, 3.2, 2.6, 16));

open my $f, '>', $ARGV[0] || 'audacious.fti' or die;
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
