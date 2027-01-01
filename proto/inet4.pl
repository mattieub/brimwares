# AF_INET only TCP connect + UDP send, to see which output path is hooked.
use Socket;
$peer = $ARGV[0];
socket(S, AF_INET, SOCK_STREAM, getprotobyname("tcp")) || die "socket: $!";
connect(S, sockaddr_in(80, inet_aton($peer))) || die "connect: $!";
syswrite(S, "HEAD / HTTP/1.0\r\n\r\n", 19);
sysread(S, $buf, 512);
close(S);
socket(U, AF_INET, SOCK_DGRAM, getprotobyname("udp")) || die "socket: $!";
send(U, "x" x 20, 0, sockaddr_in(9, inet_aton($peer))) || die "send: $!";
close(U);
print "tcp+udp done\n";
