# ircd.pl PORT LOG [WAIT]: a small IRC server for the test of Irssi
# (irctest.sh). One client, on 127.0.0.1:PORT; every line it sends goes
# to LOG ("< line"), and every line sent to it ("> line"). It welcomes
# the client (001-005, MOTD), answers its JOIN of #brim, says there
# "!echo TEXT" (UTF-8: accents and the euro sign), waits for the echo of
# the Perl script, waits WAIT seconds (the shot of the window), then
# asks the client in private to quit ("!quit"), and ends at its QUIT.
use strict;
use warnings;
use IO::Socket::INET;

my ($port, $log, $wait) = @ARGV;
$wait ||= 0;
alarm 180;
my $l = IO::Socket::INET->new(LocalAddr => '127.0.0.1', LocalPort => $port,
	Listen => 1, ReuseAddr => 1) or die "ircd.pl: listen on $port: $!\n";
open my $lg, '>', $log or die "ircd.pl: $log: $!\n";
binmode $lg;
select((select($lg), $| = 1)[0]);
my $c = $l->accept or die "ircd.pl: accept: $!\n";
binmode $c;
$c->autoflush(1);

my $srv = 'irc.brim.test';
my $nick = '*';
# héllo wörld €, in UTF-8
my $text = "h\xc3\xa9llo w\xc3\xb6rld \xe2\x82\xac";
my ($welcomed, $joined);
sub out { print $c "$_[0]\r\n"; print $lg "> $_[0]\n" }

while (my $line = <$c>) {
	$line =~ s/\r?\n$//;
	print $lg "< $line\n";
	my @w = split / /, $line;
	my $cmd = uc($w[0] // '');
	my $arg = uc($w[1] // '');
	if ($cmd eq 'CAP' && $arg eq 'LS') {
		out(":$srv CAP * LS :");
	} elsif ($cmd eq 'NICK') {
		($nick = $w[1]) =~ s/^://;
	} elsif ($cmd eq 'USER' && !$welcomed) {
		$welcomed = 1;
		out(":$srv 001 $nick :Welcome to the brimbelle test network $nick");
		out(":$srv 002 $nick :Your host is $srv, running brimircd-1");
		out(":$srv 003 $nick :This server was created today");
		out(":$srv 004 $nick $srv brimircd-1 i nt");
		out(":$srv 005 $nick CHANTYPES=# NETWORK=BrimTest CASEMAPPING=ascii :are supported by this server");
		out(":$srv 375 $nick :- $srv Message of the day -");
		out(":$srv 372 $nick :- Irssi on IRIX");
		out(":$srv 376 $nick :End of /MOTD command.");
	} elsif ($cmd eq 'PING') {
		(my $t = $w[1] // '') =~ s/^://;
		out(":$srv PONG $srv :$t");
	} elsif ($cmd eq 'JOIN' && !$joined && $line =~ /#brim/) {
		# (not the "JOIN :" without a channel that Irssi sends before it
		# registers)
		$joined = 1;
		out(":$nick!brim\@localhost JOIN :#brim");
		out(":$srv 332 $nick #brim :the brimbelle test channel");
		out(":$srv 353 $nick = #brim :$nick \@tester");
		out(":$srv 366 $nick #brim :End of /NAMES list.");
		out(":tester!t\@localhost PRIVMSG #brim :!echo $text");
	} elsif ($cmd eq 'PRIVMSG' && $line =~ /^PRIVMSG #brim :echo: /) {
		sleep $wait;
		out(":tester!t\@localhost PRIVMSG $nick :!quit");
	} elsif ($cmd eq 'QUIT') {
		last;
	}
}
close $c;
