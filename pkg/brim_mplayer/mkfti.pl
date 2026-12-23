# mkfti.pl: the badge of MPlayer for the IRIX desktop (mplayer.fti), drawn
# after the MPlayer icon (etc/mplayer256x256.png): a dark blue square
# turned behind a light blue one, a white face, a blue ring and the black
# triangle of "play". Convex polygons only (the IRIX GL does not fill the
# concave ones); IconSmith box 100 x 100, y up, the badge above the mat.
# color(n): base palette; color(-(16a+b)): 50/50 dither of a and b.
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
# square of half side h centred on (cx, cy), turned by a degrees, corners
# cut by c
sub square {
	my ($cx, $cy, $h, $a, $c) = @_;
	my $r = $a * $PI / 180;
	my @q = $c ? ([$h - $c, -$h], [$h, -$h + $c], [$h, $h - $c], [$h - $c, $h],
		[-$h + $c, $h], [-$h, $h - $c], [-$h, -$h + $c], [-$h + $c, -$h])
		: ([$h, -$h], [$h, $h], [-$h, $h], [-$h, -$h]);
	return map { [$cx + $_->[0] * cos($r) - $_->[1] * sin($r),
		$cy + $_->[0] * sin($r) + $_->[1] * cos($r)] } @q;
}

my ($cx, $cy) = (47, 64);
push @out, "#\tMPlayer - application badge (made after the MPlayer icon by mkfti.pl)", "";
poly('ombre', 'shadowcolor', ellipse(52, 32, 22, 5));
poly('carre arriere - bord', 'outlinecolor', square($cx + 7, $cy - 3, 23, 28, 0));
poly('carre arriere', -64, square($cx + 7, $cy - 3, 22, 28, 0));
poly('carre avant - bord', 'outlinecolor', square($cx, $cy, 23, 0, 4));
poly('carre avant', -71, square($cx, $cy, 22, 0, 4));
poly('face', 7, square($cx, $cy, 15.5, 0, 2.5));
poly('anneau', -76, ellipse($cx, $cy, 12, 12, 40));
poly('anneau - interieur', 7, ellipse($cx, $cy, 8.5, 8.5, 40));
poly('lecture', 0, [$cx - 3.5, $cy - 6], [$cx + 6.5, $cy], [$cx - 3.5, $cy + 6]);

open my $f, '>', $ARGV[0] || 'mplayer.fti' or die;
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
