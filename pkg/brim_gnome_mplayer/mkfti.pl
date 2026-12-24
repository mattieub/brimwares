# mkfti.pl: the badge of GNOME MPlayer for the IRIX desktop
# (gnome-mplayer.fti), drawn after the icon of gnome-mplayer
# (icons/48x48/gnome-mplayer.png): a blue film strip, its holes along
# both edges, and a green disc with the white triangle of "play" in front
# of it. Convex polygons only (the IRIX GL does not fill the concave
# ones); IconSmith box 100 x 100, y up, the badge above the mat.
# color(n): base palette; color(-(16a+b)): 50/50 dither of a and b.
# (After mkfti.pl of brim_mplayer.)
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
sub rect {
	my ($x0, $y0, $x1, $y1) = @_;
	return ([$x0, $y0], [$x1, $y0], [$x1, $y1], [$x0, $y1]);
}

push @out, "#\tGNOME MPlayer - application badge (made after the gnome-mplayer icon by mkfti.pl)", "";
poly("ombre", "shadowcolor", ellipse(50, 31, 26, 5));
# the film strip
poly("film - bord", "outlinecolor", rect(17, 45, 79, 87));
poly("film", -64, rect(18, 46, 78, 86));
for my $i (0 .. 7) {
	my $x = 20.5 + 7.5 * $i;
	poly("trou haut $i", 7, rect($x, 81, $x + 4, 84.5));
	poly("trou bas $i", 7, rect($x, 47.5, $x + 4, 51));
}
poly("image", -71, rect(21, 54, 75, 78));
# the disc and its triangle
my ($cx, $cy) = (66, 50);
poly("disque - bord", "outlinecolor", ellipse($cx, $cy, 16, 16, 40));
poly("disque", -42, ellipse($cx, $cy, 15, 15, 40));
poly("disque - reflet", 10, ellipse($cx - 1, $cy + 3, 11, 9, 32));
poly("lecture", 7, [$cx - 5, $cy - 8], [$cx + 9, $cy], [$cx - 5, $cy + 8]);

open my $f, '>', $ARGV[0] || 'gnome-mplayer.fti' or die;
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
