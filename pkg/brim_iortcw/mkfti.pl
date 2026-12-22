#!/usr/bin/perl
# mkfti.pl SVG: write on stdout an IRIX desktop badge (.fti) drawn from
# misc/iortcw.svg, the iortcw logo (brim_iortcw); after the mkfti.pl of
# brim_ioquake3.
#
# The logo is a ring broken in four arcs, two wings, a W on a stem and a
# dot, all of one red. The IRIX icon GL fills convex polygons only: the
# curves and arcs are flattened, each outline is cut into triangles (ear
# clipping), and the triangles are merged back into convex polygons. Black
# outlines and a shadow on the pad of the generic executable icon complete
# it. Colour: red 1 of the IRIX icon palette.
# Placement as netsurf.fti: centre (50, 63), at most 60 units high and 84
# wide, in the 100 x 100 box of IconSmith, above the pad.
use strict;
use warnings;

my $PI = 3.14159265358979;
my ($svg) = @ARGV;
die "usage: mkfti.pl SVG\n" unless defined $svg;
open(my $fh, '<', $svg) or die "mkfti.pl: $svg: $!\n";
my $s = do { local $/; <$fh> };
close $fh;

# the layer and some paths are moved by translate(0, y)
my ($gy) = $s =~ /<g\b[^>]*?transform="translate\(\s*0\s*,\s*([-\d.]+)\s*\)"/s
	or die "mkfti.pl: no translated layer in $svg\n";
my @paths;
while ($s =~ /<path\b(.*?)\/>/sg) {
	my $p = $1;
	my ($d) = $p =~ /\sd="([^"]+)"/ or die "mkfti.pl: path without data\n";
	my $dy = $gy;
	if ($p =~ /transform="([^"]+)"/) {
		my $t = $1;
		$t =~ /^translate\(\s*0\s*,\s*([-\d.]+)\s*\)$/
			or die "mkfti.pl: transform $t not handled\n";
		$dy += $1;
	}
	push @paths, [$d, $dy];
}
die "mkfti.pl: expected 5 paths in $svg, found " . scalar(@paths) . "\n"
	unless @paths == 5;

# circular arc (rx = ry, no rotation) from (x1, y1): the points after it
sub arc {
	my ($x1, $y1, $r, $ry, $rot, $fa, $fs, $x2, $y2) = @_;
	die "mkfti.pl: only circular arcs are handled\n" if $r != $ry || $rot != 0;
	my ($mx, $my) = (($x1 - $x2) / 2, ($y1 - $y2) / 2);
	my $d2 = $mx * $mx + $my * $my;
	$r = sqrt($d2) if $r * $r < $d2;
	my $k = $d2 > 0 ? sqrt(($r * $r - $d2) / $d2) : 0;
	$k = -$k if $fa == $fs;
	my ($cx, $cy) = ($k * $my + ($x1 + $x2) / 2, -$k * $mx + ($y1 + $y2) / 2);
	my $t1 = atan2($y1 - $cy, $x1 - $cx);
	my $dt = atan2($y2 - $cy, $x2 - $cx) - $t1;
	if ($fs && $dt < 0) { $dt += 2 * $PI } elsif (!$fs && $dt > 0) { $dt -= 2 * $PI }
	my $n = int(abs($dt) / (2 * $PI) * 32 + 0.5);
	$n = 2 if $n < 2;
	return map { my $a = $t1 + $dt * $_ / $n; [$cx + $r * cos($a), $cy + $r * sin($a)] } 1 .. $n;
}

# path data -> its subpaths, lists of SVG points (curves and arcs flattened)
sub subpaths {
	my ($d, $dy) = @_;
	my @tok = ($d =~ /([MLCAZmlcaz]|[-+]?(?:\d+\.?\d*|\.\d+)(?:[eE][-+]?\d+)?)/g);
	my (@sub, @cur, $cmd);
	my ($x, $y, $sx, $sy) = (0, 0, 0, 0);
	while (@tok) {
		my $t = shift @tok;
		if ($t =~ /^[A-Za-z]$/) {
			$cmd = $t;
			if ($cmd eq 'z' || $cmd eq 'Z') {
				push @sub, [@cur] if @cur;
				@cur = ();
				($x, $y) = ($sx, $sy);
			}
			next;
		}
		die "mkfti.pl: no command before numbers\n" unless defined $cmd;
		unshift @tok, $t;
		my ($ox, $oy) = $cmd =~ /^[a-z]$/ ? ($x, $y) : (0, 0);
		my $C = uc $cmd;
		if ($C eq 'M' || $C eq 'L') {
			my ($px, $py) = splice(@tok, 0, 2);
			($x, $y) = ($ox + $px, $oy + $py);
			if ($C eq 'M') {
				push @sub, [@cur] if @cur;
				@cur = ();
				($sx, $sy) = ($x, $y);
				$cmd = $cmd eq 'm' ? 'l' : 'L';	# further pairs: lineto
			}
			push @cur, [$x, $y];
		} elsif ($C eq 'C') {
			my @c = splice(@tok, 0, 6);
			@c = map { $c[$_] + ($_ % 2 ? $oy : $ox) } 0 .. 5;
			for my $i (1 .. 12) {
				my $t = $i / 12;
				my $u = 1 - $t;
				push @cur, [$u*$u*$u*$x + 3*$u*$u*$t*$c[0] + 3*$u*$t*$t*$c[2] + $t*$t*$t*$c[4],
				            $u*$u*$u*$y + 3*$u*$u*$t*$c[1] + 3*$u*$t*$t*$c[3] + $t*$t*$t*$c[5]];
			}
			($x, $y) = ($c[4], $c[5]);
		} elsif ($C eq 'A') {
			my @a = splice(@tok, 0, 7);
			my ($ex, $ey) = ($ox + $a[5], $oy + $a[6]);
			push @cur, arc($x, $y, @a[0 .. 4], $ex, $ey);
			($x, $y) = ($ex, $ey);
		} else {
			die "mkfti.pl: SVG command $cmd not handled\n";
		}
	}
	push @sub, [@cur] if @cur;
	return map { [map { [$_->[0], $_->[1] + $dy] } @$_] } @sub;
}

my @svgsub = map { subpaths(@$_) } @paths;

# fit the bounding box in 84 x 60 icon units around (50, 63); y goes up
my ($x0, $x1, $y0, $y1) = (1e9, -1e9, 1e9, -1e9);
for my $p (map { @$_ } @svgsub) {
	$x0 = $p->[0] if $p->[0] < $x0; $x1 = $p->[0] if $p->[0] > $x1;
	$y0 = $p->[1] if $p->[1] < $y0; $y1 = $p->[1] if $p->[1] > $y1;
}
my $K = 60 / ($y1 - $y0);
$K = 84 / ($x1 - $x0) if 84 / ($x1 - $x0) < $K;
my ($BX, $BY) = (($x0 + $x1) / 2, ($y0 + $y1) / 2);
sub T { my ($x, $y) = @_; return [50 + ($x - $BX) * $K, 63 - ($y - $BY) * $K]; }

sub icon_poly {	# no repeated points, no closing point, counter-clockwise
	my ($sp) = @_;
	my @q;
	for my $p (map { T(@$_) } @$sp) {
		next if @q && abs($p->[0] - $q[-1][0]) < 1e-6 && abs($p->[1] - $q[-1][1]) < 1e-6;
		push @q, $p;
	}
	pop @q if abs($q[0][0] - $q[-1][0]) < 1e-6 && abs($q[0][1] - $q[-1][1]) < 1e-6;
	@q = reverse @q if area(\@q) < 0;
	return \@q;
}

sub area {
	my ($p) = @_;
	my $a = 0;
	for my $i (0 .. $#$p) {
		my ($u, $v) = ($p->[$i], $p->[($i + 1) % @$p]);
		$a += $u->[0] * $v->[1] - $v->[0] * $u->[1];
	}
	return $a / 2;
}

sub cross {
	my ($a, $b, $c) = @_;
	return ($b->[0] - $a->[0]) * ($c->[1] - $b->[1]) - ($b->[1] - $a->[1]) * ($c->[0] - $b->[0]);
}

sub convex {	# counter-clockwise, collinear points allowed
	my ($p) = @_;
	for my $i (0 .. $#$p) {
		return 0 if cross($p->[$i], $p->[($i + 1) % @$p], $p->[($i + 2) % @$p]) < -1e-9;
	}
	return 1;
}

sub inside_tri {
	my ($p, $a, $b, $c) = @_;
	my $d1 = ($b->[0]-$a->[0])*($p->[1]-$a->[1]) - ($b->[1]-$a->[1])*($p->[0]-$a->[0]);
	my $d2 = ($c->[0]-$b->[0])*($p->[1]-$b->[1]) - ($c->[1]-$b->[1])*($p->[0]-$b->[0]);
	my $d3 = ($a->[0]-$c->[0])*($p->[1]-$c->[1]) - ($a->[1]-$c->[1])*($p->[0]-$c->[0]);
	return $d1 >= 0 && $d2 >= 0 && $d3 >= 0;
}

# ear clipping on vertex indices, then greedy merge into convex polygons
sub convex_parts {
	my ($P) = @_;
	my @idx = (0 .. $#$P);
	my @tri;
	my $guard = 0;
	while (@idx > 3) {
		die "mkfti.pl: triangulation failed\n" if ++$guard > 100000;
		my $n = @idx;
		my $cut = 0;
		for my $k (0 .. $n - 1) {
			my ($ia, $ib, $ic) = ($idx[($k - 1) % $n], $idx[$k], $idx[($k + 1) % $n]);
			my ($a, $b, $c) = ($P->[$ia], $P->[$ib], $P->[$ic]);
			my $cr = cross($a, $b, $c);
			if (abs($cr) < 1e-9) {	# collinear: drop the middle point
				splice(@idx, $k, 1);
				$cut = 1;
				last;
			}
			next if $cr < 0;
			my $ear = 1;
			for my $j (@idx) {
				next if $j == $ia || $j == $ib || $j == $ic;
				if (inside_tri($P->[$j], $a, $b, $c)) { $ear = 0; last; }
			}
			next unless $ear;
			push @tri, [$ia, $ib, $ic];
			splice(@idx, $k, 1);
			$cut = 1;
			last;
		}
		die "mkfti.pl: no ear found\n" unless $cut;
	}
	push @tri, [@idx] if @idx == 3 && abs(cross(map { $P->[$_] } @idx)) > 1e-9;
	my @poly = @tri;
	my $merged = 1;
	while ($merged) {
		$merged = 0;
		OUTER: for my $i (0 .. $#poly) {
			for my $j ($i + 1 .. $#poly) {
				my $m = merge($P, $poly[$i], $poly[$j]);
				next unless $m;
				$poly[$i] = $m;
				splice(@poly, $j, 1);
				$merged = 1;
				last OUTER;
			}
		}
	}
	return map { [map { $P->[$_] } @$_] } @poly;
}

sub merge {	# two index polygons sharing an edge: their union if convex
	my ($P, $A, $B) = @_;
	my ($na, $nb) = (scalar @$A, scalar @$B);
	for my $i (0 .. $na - 1) {
		my ($u, $v) = ($A->[$i], $A->[($i + 1) % $na]);
		for my $j (0 .. $nb - 1) {
			next unless $B->[$j] == $v && $B->[($j + 1) % $nb] == $u;
			# A from v round to u, then B after u up to before v
			my @m;
			for my $k (0 .. $na - 1) { push @m, $A->[($i + 1 + $k) % $na]; }
			for my $k (2 .. $nb - 1) { push @m, $B->[($j + $k) % $nb]; }
			return undef if @m > 255;
			return convex([map { $P->[$_] } @m]) ? \@m : undef;
		}
	}
	return undef;
}

sub clip_y {	# convex polygon cut by the line Y = $y: the part above or below
	my ($p, $y, $above) = @_;
	my $in = sub { $above ? $_[0][1] >= $y : $_[0][1] <= $y };
	my @o;
	for my $i (0 .. $#$p) {
		my ($a, $b) = ($p->[$i], $p->[($i + 1) % @$p]);
		my ($ia, $ib) = ($in->($a), $in->($b));
		push @o, $a if $ia;
		if ($ia != $ib) {
			my $t = ($y - $a->[1]) / ($b->[1] - $a->[1]);
			push @o, [$a->[0] + $t * ($b->[0] - $a->[0]), $y];
		}
	}
	return @o >= 3 && abs(area(\@o)) > 0.01 ? \@o : undef;
}


sub fmt { my ($v) = @_; my $s = sprintf("%.2f", $v); $s = "0.00" if $s eq "-0.00"; return $s; }

sub poly_out {
	my ($name, $c, $p) = @_;
	die "mkfti.pl: $name: not convex\n" unless convex($p);
	my $o = "\n#\t$name\n\t\tcolor($c);\n\t\tbgnpolygon();\n";
	$o .= "\t\t\tvertex(" . fmt($_->[0]) . ", " . fmt($_->[1]) . ");\n" for @$p;
	return $o . "\t\tendpolygon();\n";
}

my @shape = map { icon_poly($_) } @svgsub;
my $out = "#\tiortcw single player - badge drawn from misc/iortcw.svg of iortcw\n"
	. "#\tby mkfti.pl of brim_iortcw (red)\n";

# shadow on the pad, as netsurf.fti: an isometric ellipse (2:1)
my @sh;
for my $i (0 .. 47) {
	my $a = 2 * $PI * $i / 48;
	push @sh, [52 + 22 * cos($a), 31 + 11 * sin($a)];
}
$out .= poly_out("Shadow", "shadowcolor", \@sh);

for my $n (0 .. $#shape) {
	my $k = 0;
	for my $part (convex_parts($shape[$n])) {
		$k++;
		$out .= poly_out("Shape " . ($n + 1) . ", part $k", "1", $part);
	}
}
for my $n (0 .. $#shape) {
	die "mkfti.pl: outline too long\n" if @{$shape[$n]} > 255;
	$out .= "\n#\tShape " . ($n + 1) . " - outline\n\t\tcolor(outlinecolor);\n\t\tbgnclosedline();\n";
	$out .= "\t\t\tvertex(" . fmt($_->[0]) . ", " . fmt($_->[1]) . ");\n" for @{$shape[$n]};
	$out .= "\t\tendclosedline();\n";
}
print $out;
