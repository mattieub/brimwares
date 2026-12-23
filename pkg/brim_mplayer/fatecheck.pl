# fatecheck.pl Y4M REF: compare the frames of a YUV4MPEG2 file (mplayer
# -vo yuv4mpeg) with a reference of the FFmpeg test suite (FATE), lines
# "0, pts, dts, duration, size, checksum": the Adler-32 (framecrc, 0x...)
# or the MD5 (framemd5) of each raw frame, in decoding output order.
# Prints "matched/reference frames" and exits 1 if a frame differs or is
# missing.
use strict;
use warnings;
use Digest::MD5 qw(md5_hex);

# the framecrc of FFmpeg starts from 0 (av_adler32_update(0, ...)), not
# from the 1 of zlib
sub adler32 {
	my ($a, $b) = (0, 0);
	my @c = unpack('C*', $_[0]);
	while (@c) {
		# 5552 bytes keep the sums below 2^32 before the modulo
		for my $x (splice(@c, 0, 5552)) { $a += $x; $b += $a; }
		$a %= 65521; $b %= 65521;
	}
	return ($b << 16) | $a;
}

# -skip N: the first N frames of mplayer are not in the reference (it
# shows a frame FFmpeg drops at the start); -count N: compare N frames
# only (the end of a cut file, where mplayer and FFmpeg do not give the
# same last frames)
my ($skip, $count) = (0, 0);
while (@ARGV && $ARGV[0] =~ /^-(skip|count)$/) {
	my $o = shift;
	my $v = shift;
	die "fatecheck.pl: $o: not a number\n" unless defined $v && $v =~ /^\d+$/;
	if ($o eq '-skip') { $skip = $v } else { $count = $v }
}
my ($y4m, $ref) = @ARGV;
open my $r, '<', $ref or die "$ref: $!\n";
my @want;
while (<$r>) {
	next if /^#/;
	my @f = split /\s*,\s*/;
	next unless @f >= 6 && $f[0] eq '0';
	chomp $f[5];
	push @want, [$f[4], $f[5]];
}
close $r;
open my $y, '<', $y4m or die "$y4m: $!\n";
binmode $y;
my $hdr = <$y>;
die "$y4m: not YUV4MPEG2\n" unless defined $hdr && $hdr =~ /^YUV4MPEG2 /;
my ($w) = $hdr =~ / W(\d+)/;
my ($h) = $hdr =~ / H(\d+)/;
my $size = $w * $h + 2 * (int(($w + 1) / 2) * int(($h + 1) / 2));
my ($n, $ok) = (0, 0);
my @bad;
while (defined(my $fl = <$y>)) {
	die "$y4m: frame header: $fl" unless $fl =~ /^FRAME/;
	my $got = read($y, my $data, $size);
	last unless defined $got && $got == $size;
	if ($skip > 0) { $skip--; next; }
	last if $n >= @want || ($count && $n >= $count);
	my ($sz, $sum) = @{$want[$n]};
	my $mine = $sum =~ /^0x/ ? sprintf('0x%08x', adler32($data)) : md5_hex($data);
	if ($sz == $size && lc($mine) eq lc($sum)) { $ok++ } else { push @bad, $n }
	$n++;
}
close $y;
my $total = $count && $count < @want ? $count : @want;
print "$ok/$total";
print " (first differing frame: $bad[0])" if @bad;
print " (", $total - $n, " missing)" if $n < $total;
print "\n";
exit($ok == $total ? 0 : 1);
