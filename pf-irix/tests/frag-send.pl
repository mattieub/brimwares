#!/usr/bin/perl
# frag-send.pl HOST [PORT [SIZE [COUNT]]]: sends COUNT UDP datagrams of
# SIZE bytes (4000 by default: 3 fragments on Ethernet) to HOST:PORT.
# For the reassembly test of PF on IRIX (tests/tables-norm-v6.conf).
use strict;
use Socket;
my ($host, $port, $size, $count) = @ARGV;
die "usage: frag-send.pl HOST [PORT [SIZE [COUNT]]]\n" unless $host;
$port ||= 9999; $size ||= 4000; $count ||= 1;
socket(my $s, PF_INET, SOCK_DGRAM, getprotobyname('udp')) or die "socket: $!\n";
my $to = sockaddr_in($port, inet_aton($host) || die "$host ?\n");
for my $i (1 .. $count) {
	my $d = sprintf("pf-irix %d/%d ", $i, $count);
	$d .= 'x' x ($size - length $d);
	defined(send($s, $d, 0, $to)) or die "send: $!\n";
	printf "%d bytes -> %s:%d\n", length $d, $host, $port;
}
