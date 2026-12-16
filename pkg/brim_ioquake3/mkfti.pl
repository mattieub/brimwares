#!/usr/bin/perl
# mkfti.pl SVG client|server: write on stdout an IRIX desktop badge (.fti)
# drawn from misc/quake3.svg, the ioquake3 logo (brim_ioquake3).
#
# The logo is a central spike and two hooked wings, in a red gradient (the
# spike bright at the bottom, the wings bright at the top). The IRIX icon
# GL fills convex polygons only: the curves are flattened, each outline is
# cut into triangles (ear clipping), the triangles are merged back into
# convex polygons, and each polygon is split at the middle of the gradient
# into a bright and a dark part. Black outlines and a shadow on the pad of
# the generic executable icon complete it. Colours: 0..15 the IRIX icon
# palette, -(16*a+b) a 50/50 dither of a and b (as in netsurf.fti):
#   client: red 1, dark red -16 (red and black)
#   server: white 7, dark grey 8
# Placement as netsurf.fti: centre (50, 63), 60 units high, in the
# 100 x 100 box of IconSmith, above the pad.
use strict;
use warnings;

my ($svg, $variant) = @ARGV;
die "usage: mkfti.pl SVG client|server\n"
	unless defined $variant && ($variant eq 'client' || $variant eq 'server');
my %col = $variant eq 'client' ? (bright => '1', dark => '-16')
                               : (bright => '7', dark => '8');

open(my $fh, '<', $svg) or die "mkfti.pl: $svg: $!\n";
my $s = do { local $/; <$fh> };
close $fh;
my @d = ($s =~ /\sd="([^"]+)"/g);
die "mkfti.pl: expected 3 paths in $svg, found " . scalar(@d) . "\n"
	unless @d == 3;

my $K = 60 / 64;		# 64 SVG units -> 60 icon units
my ($CX, $CY, $SX, $SY) = (50, 63, 32.5, 32);
sub T { my ($x, $y) = @_; return [$CX + ($x - $SX) * $K, $CY - ($y - $SY) * $K]; }

# path -> list of points (absolute M, L, C, Z only), curves flattened
sub flatten {
	my ($d) = @_;
	my @tok = ($d =~ /([MLCZmlcz]|-?\d+(?:\.\d+)?(?:[eE]-?\d+)?)/g);
	my (@pts, $cur, $cmd);
	while (@tok) {
		my $t = shift @tok;
		if ($t =~ /^[A-Za-z]$/) {
			die "mkfti.pl: SVG command $t not handled\n" if $t =~ /[mlc]/;
			$cmd = $t;
			next if $cmd ne 'Z' && $cmd ne 'z';
			last;
		}
		unshift @tok, $t;
		if ($cmd eq 'M' || $cmd eq 'L') {
			my ($x, $y) = splice(@tok, 0, 2);
			$cur = [$x, $y];
			push @pts, $cur;
		} elsif ($cmd eq 'C') {
			my @c = splice(@tok, 0, 6);
			my ($x0, $y0) = @$cur;
			for my $i (1 .. 12) {
				my $t = $i / 12;
				my $u = 1 - $t;
				my $x = $u*$u*$u*$x0 + 3*$u*$u*$t*$c[0] + 3*$u*$t*$t*$c[2] + $t*$t*$t*$c[4];
				my $y = $u*$u*$u*$y0 + 3*$u*$u*$t*$c[1] + 3*$u*$t*$t*$c[3] + $t*$t*$t*$c[5];
				push @pts, [$x, $y];
			}
			$cur = [$c[4], $c[5]];
		} else {
			die "mkfti.pl: no command before numbers\n";
		}
	}
	my @p = map { T(@$_) } @pts;
	# no repeated points, no closing point
	my @q;
	for my $p (@p) {
		next if @q && abs($p->[0] - $q[-1][0]) < 1e-6 && abs($p->[1] - $q[-1][1]) < 1e-6;
		push @q, $p;
	}
	pop @q if abs($q[0][0] - $q[-1][0]) < 1e-6 && abs($q[0][1] - $q[-1][1]) < 1e-6;
	@q = reverse @q if area(\@q) < 0;	# counter-clockwise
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

my @shape = map { flatten($_) } @d;	# spike, left wing, right wing
# middle of each gradient, where its colour is half way between the
# bright and the dark tone: spike from y=64 (red) to y=0 (dark), wings
# from y=19.05 (red) to y=59 (dark), in SVG units
my $mid = (255 - (255 + 128) / 2) / (255 - 89);
my $ys = T(0, 64 - $mid * 64)->[1];			# spike: bright below
my $yw = T(0, 19.054 + $mid * (59 - 19.054))->[1];	# wings: bright above

my $out = "#\tioquake3 " . ($variant eq 'client' ? 'client' : 'dedicated server')
	. " - badge drawn from misc/quake3.svg of ioquake3\n"
	. "#\tby mkfti.pl of brim_ioquake3 (" . ($variant eq 'client' ? 'red' : 'grey') . ")\n";

# shadow on the pad, as netsurf.fti: an isometric ellipse (2:1)
my @sh;
for my $i (0 .. 47) {
	my $a = 2 * 3.14159265358979 * $i / 48;
	push @sh, [52 + 22 * cos($a), 31 + 11 * sin($a)];
}
$out .= poly_out("Shadow", "shadowcolor", \@sh);

my @names = ("Spike", "Left wing", "Right wing");
for my $n (0 .. 2) {
	my $k = 0;
	for my $part (convex_parts($shape[$n])) {
		$k++;
		my ($y, $bright_above) = $n == 0 ? ($ys, 0) : ($yw, 1);
		my $hi = clip_y($part, $y, 1);
		my $lo = clip_y($part, $y, 0);
		$out .= poly_out("$names[$n] $k, " . ($bright_above ? "bright" : "dark"),
			$bright_above ? $col{bright} : $col{dark}, $hi) if $hi;
		$out .= poly_out("$names[$n] $k, " . ($bright_above ? "dark" : "bright"),
			$bright_above ? $col{dark} : $col{bright}, $lo) if $lo;
	}
}
for my $n (0 .. 2) {
	die "mkfti.pl: outline too long\n" if @{$shape[$n]} > 255;
	$out .= "\n#\t$names[$n] - outline\n\t\tcolor(outlinecolor);\n\t\tbgnclosedline();\n";
	$out .= "\t\t\tvertex(" . fmt($_->[0]) . ", " . fmt($_->[1]) . ");\n" for @{$shape[$n]};
	$out .= "\t\tendclosedline();\n";
}
print $out;
