# perl tcpstall.pl HOST DELAY_US: over a TCP connection to HOST (::1 or
# 127.0.0.1), a writer sends 40000 lines of 27 bytes as fast as it can,
# and a reader reads them 27 bytes at a time, sleeping DELAY_US
# microseconds after each read: the longest time the reader waited for
# data. On IRIX 6.5.30 (29/12/2026): ::1 with 300 us, 3.167 s;
# 127.0.0.1 with 300 us, 0.004 s; both with 0 us, under 0.1 s. (See
# TESTS in brim_neon.txt: the request test fail_excess_1xx.)
use strict;
use warnings;
use IO::Socket::IP;
use IO::Select;
use Time::HiRes qw(time usleep);

my ($host, $delay) = @ARGV;
die "usage: perl tcpstall.pl HOST DELAY_US\n" unless defined $delay;
my $l = IO::Socket::IP->new(LocalHost => $host, LocalPort => 0, Listen => 1,
	ReuseAddr => 1) or die "listen: $!";
my $port = $l->sockport;
my $pid = fork;
die "fork: $!" unless defined $pid;
if (!$pid) {
	my $c = $l->accept or exit 1;
	my $m = "HTTP/1.1 100 Continue\r\n\r\n";
	for (1 .. 40000) { syswrite($c, $m) or exit 0 }
	exit 0;
}
close $l;
my $s = IO::Socket::IP->new(PeerHost => $host, PeerPort => $port)
	or die "connect: $!";
my $sel = IO::Select->new($s);
my ($max, $n, $buf, $t0) = (0, 0, "", time);
while (1) {
	my $t = time;
	my @r = $sel->can_read(10);
	my $w = time - $t;
	$max = $w if $w > $max;
	last unless @r;
	my $k = sysread($s, $buf, 27);
	last unless $k;
	$n += $k;
	usleep($delay) if $delay;
}
printf "%s, %d us after each read: %d bytes in %.1f s, longest wait %.3f s\n",
	$host, $delay, $n, time - $t0, $max;
kill 9, $pid;
waitpid $pid, 0;
