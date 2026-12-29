# brimtest.pl: the Perl script of the test of Irssi (irctest.sh), run
# from scripts/autorun. It joins #brim once the server has welcomed it
# ("event connected": a handler of "event 001" added by a script runs
# before the one of Irssi that marks the server connected, and a JOIN
# from there is refused with "Not connected to server"),
# answers "!echo TEXT" on a channel with "echo: TEXT", and "!quit" in
# private with the versions of Irssi and Perl, then quits.
use strict;
use warnings;
use Irssi;

our $VERSION = '1';
our %IRSSI = (
	name        => 'brimtest',
	description => 'the test of brim_irssi',
	license     => 'BSD-2-Clause',
);

Irssi::signal_add('event connected', sub { $_[0]->command('join #brim') });
Irssi::signal_add('message public', sub {
	my ($server, $msg, $nick, $address, $target) = @_;
	$server->command("msg $target echo: $1") if $msg =~ /^!echo (.*)/;
});
Irssi::signal_add('message private', sub {
	my ($server, $msg, $nick) = @_;
	return unless $msg eq '!quit';
	$server->command("msg $nick bye from Irssi " . Irssi::parse_special('$J') .
		', Perl ' . sprintf('%vd', $^V));
	Irssi::timeout_add_once(1000, sub { Irssi::command('quit done') }, undef);
});
