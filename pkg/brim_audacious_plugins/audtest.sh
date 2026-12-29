#!/bin/sh
# [ONLY="wav ..."] [RADIO=URL] audtest.sh [FILE.mp3]: the staged Audacious (brim_audacious + brim_audacious_plugins,
# with brim_flac and brim_libsndfile staged), before its installation.
# Audacious looks for its plugins and data only in the paths built into
# libaudcore (/usr/brimbelle/lib32/audacious, /usr/brimbelle/share/audacious:
# on IRIX it cannot find its own path, to relocate them): for this test
# only, a copy of libaudcore.so.6, first in the root path of rld, has
# them replaced by two paths of the same length, links to the stages.
# 1. headless (-H), the SDL output through the irix driver of SDL, as it
#    plays, but into a file: aldump.so (aldump.c, beside this script),
#    first in the list of rld, takes the place of alWriteFrames() of the
#    Audio Library and writes what the device would get, without sound:
#    a test signal in WAV (sndfile plugin), FLAC, Ogg Vorbis, Ogg Opus,
#    and an MP3, compared with the decoders of brimbelle (the disk
#    driver of SDL, used for 4.6.2-1, writes the samples in the format
#    the program names, unconverted: it did not see that the SDL output
#    named the wrong byte order);
#    the FLAC file again through HTTP and the neon plugin, from a server
#    on the loopback; with RADIO=URL, an internet radio for 30 s;
# 2. with DISPLAY: the GTK interface, a screenshot, without sound
#    (SDL_AUDIODRIVER=dummy).
D=$HOME/brimbelle
S=$D/stage
T=$HOME/tst
B=/usr/brimbelle
rm -rf $T
mkdir -p $T/datadir $T/root$B/lib32 $T/home $T/out
ln -s $S/brim_audacious_plugins$B/lib32/audacious $T/plugins
for f in $S/brim_audacious$B/share/audacious/* $S/brim_audacious_plugins$B/share/audacious/*; do
	[ -e "$f" ] && ln -s $f $T/datadir/
done
perl -we '
	my ($in, $out) = @ARGV;
	local $/; open my $i, "<", $in or die; binmode $i; my $d = <$i>; close $i;
	my $n1 = ($d =~ s{/usr/brimbelle/lib32/audacious\0}{/usr/people/claude/tst/plugins\0}g);
	my $n2 = ($d =~ s{/usr/brimbelle/share/audacious\0}{/usr/people/claude/tst/datadir\0}g);
	die "replaced $n1 and $n2\n" unless $n1 == 1 && $n2 == 1;
	open my $o, ">", $out or die; binmode $o; print $o $d; close $o;
' $S/brim_audacious$B/lib32/libaudcore.so.6.0.0 $T/root$B/lib32/libaudcore.so.6 || exit 1
chmod 755 $T/root$B/lib32/libaudcore.so.6
R=$T/root:$S/brim_audacious:$S/brim_audacious_plugins:$S/brim_flac:$S/brim_libsndfile:$S/brim_neon:/
A=$S/brim_audacious$B/bin/audacious
F=$S/brim_flac$B/bin/flac
C=$S/brim_libsndfile$B/bin/sndfile-convert
# an MP3 to play: the first argument, or the first of the sample of
# the music collection of iris (build/tmp/mus/mp3.list)
M=$D/build/tmp/mus/mp3.list


# the test signal: 10 s, stereo: 440 Hz left, 660 Hz right, with a
# little noise, at -6 dB; in 16 bits at 44.1 kHz, and in 32-bit float at
# 44.1 kHz and at 48 kHz (Opus) for the lossy encoders: sndfile-convert
# scales an integer input to full scale before Vorbis or Opus (its
# SFC_CALC_SIGNAL_MAX is not normalized, so the maximum of 16-bit
# samples is above 1.0), and the decoders would then clip; a float input
# below 1.0 is encoded as it is
mksig() {
	perl -we '
		my ($out, $rate, $float) = @ARGV; my $n = 10 * $rate; my $pi = 4 * atan2(1, 1);
		srand(1);
		my $data = "";
		for my $i (0 .. $n - 1) {
			my $l = 0.45 * sin(2 * $pi * 440 * $i / $rate) + 0.05 * (rand() - 0.5);
			my $r = 0.45 * sin(2 * $pi * 660 * $i / $rate) + 0.05 * (rand() - 0.5);
			if ($float) {
				$data .= pack("V2", unpack("L2", pack("f2", $l, $r)));
			} else {
				$data .= pack("s<s<", int($l * 32767), int($r * 32767));
			}
		}
		my ($fmt, $bytes) = $float ? (3, 4) : (1, 2);
		open my $o, ">", $out or die; binmode $o;
		print $o "RIFF", pack("V", 36 + length $data), "WAVEfmt ",
			pack("VvvVVvv", 16, $fmt, 2, $rate, $rate * 2 * $bytes, 2 * $bytes, 8 * $bytes),
			"data", pack("V", length $data), $data;
		close $o;
	' $1 $2 $3
}
mksig $T/in.wav 44100 0
mksig $T/inf.wav 44100 1
mksig $T/inf48.wav 48000 1
env _RLDN32_ROOT=$R $F -s -8 -o $T/in.flac $T/in.wav
env _RLDN32_ROOT=$R $C -vorbis $T/inf.wav $T/in.ogg
env _RLDN32_ROOT=$R $C -opus $T/inf48.wav $T/in.opus
# the reference decoder of Vorbis and Opus (dec16.c, beside this script)
c99 -n32 -O2 -I$B/include -I$B/include/opus -o $T/dec16 $D/pkg/brim_audacious_plugins/dec16.c \
	-L$B/lib32 -Wl,-rpath,$B/lib32 -lopusfile -lopus -lvorbisfile -lvorbis -logg -lm 2> /dev/null || exit 1
c99 -n32 -O2 -shared -o $T/aldump.so $D/pkg/brim_audacious_plugins/aldump.c -laudio || exit 1
mp3=${1:-`sed -n 1p $M`}
ls -l $T/in.*

# the references, raw signed 16-bit big-endian (the order of the SDL
# output on IRIX), decoded by brimbelle
perl -we 'local $/; open my $i, "<", $ARGV[0] or die; binmode $i; my $d = <$i>;
	$d = substr($d, 44); print pack("n*", unpack("v*", $d));' $T/in.wav > $T/ref-wav.raw
env _RLDN32_ROOT=$R $F -d -s -c --force-raw-format --endian=big --sign=signed $T/in.flac > $T/ref-flac.raw
# Vorbis and Opus by dec16: ov_read of vorbisfile,
# op_read_float of opusfile rounded to 16 bits (op_read would dither;
# sndfile-convert would scale them too)
for x in ogg opus; do
	$T/dec16 $T/in.$x > $T/ref-$x.raw
done
# (mpg123 -s writes the order of the host: big-endian)
/usr/brimbelle/bin/mpg123 -q -s "$mp3" > $T/ref-mp3.raw

# compare OUT with REF (interleaved stereo): the output begins with the
# silence of SDL; the offset of REF in OUT that matches best 4096
# samples of REF from its first loud one, searched within 2400 samples
# of where the first non-zero samples of both line up (two decoders of a
# lossy format may start a few samples apart; a quiet start matches
# anything), then the whole of REF at that offset, and what follows it
# (only zeros)
cmpraw() {
	perl -we '
		my ($out, $ref) = @ARGV;
		local $/;
		open my $a, "<", $out or die "$out: $!"; binmode $a; my $o = <$a>;
		open my $b, "<", $ref or die "$ref: $!"; binmode $b; my $r = <$b>;
		my @o = unpack("n*", $o); my @r = unpack("n*", $r);
		for (@o, @r) { $_ -= 65536 if $_ > 32767 }
		my $z = 0; $z++ while $z < @o && $o[$z] == 0;
		$z -= $z % 2;
		my $lr = 0; $lr++ while $lr < @r && $r[$lr] == 0;
		$lr -= $lr % 2;
		# the window: from the first loud sample of REF (a quiet start
		# matches anything)
		my $st = 0; $st++ while $st < @r && abs($r[$st]) < 2000;
		$st -= $st % 2;
		my ($best, $bsum) = (0, -1);
		for (my $off = $z - $lr - 2400; $off <= $z - $lr + 2400; $off += 2) {
			next if $off < 0;
			my $s = 0;
			for my $i ($st .. $st + 4095) { last if $off + $i > $#o; $s += abs($o[$off + $i] - $r[$i]); last if $bsum >= 0 && $s >= $bsum }
			($best, $bsum) = ($off, $s) if $bsum < 0 || $s < $bsum;
		}
		my ($max, $sum, $cnt, $big) = (0, 0, 0, 0);
		for my $i (0 .. $#r) {
			last if $best + $i > $#o;
			my $d = abs($o[$best + $i] - $r[$i]); $max = $d if $d > $max;
			$big++ if $d > 1; $sum += $d; $cnt++;
		}
		my $extra = @o - $best - $cnt; my $nz = 0;
		for my $i ($best + $cnt .. $#o) { $nz++ if $o[$i] }
		printf "ref %d samples, out %d, first non-zero at %d, REF at %d: %d compared (%s), max diff %d, mean %.4f, %d over 1; after: %d samples, %d non-zero\n",
			scalar @r, scalar @o, $z, $best, $cnt, $cnt == @r ? "all" : "NOT all", $max, $cnt ? $sum / $cnt : 0, $big, $extra, $nz;
	' $1 $2
}

# headless, without -q: with -q, the "playback stop" of the end of the
# playlist makes audacious quit at once, and the quit discards what the
# output has not played yet (playback_stop(exiting) -> output_flush): it
# is stopped (SIGTERM) when the time of the file, 10 % and 8 s have passed
# "http": the FLAC file through the neon plugin, from a small HTTP
# server on the loopback (one process for each connection, with ranges,
# for the seeks of the probe)
httpd() {
	perl -we '
		use strict; use IO::Socket::INET;
		my ($file, $portfile, $log) = @ARGV;
		open my $f, "<", $file or die; binmode $f; my $d = do { local $/; <$f> }; close $f;
		my $s = IO::Socket::INET->new(LocalAddr => "127.0.0.1", LocalPort => 0,
			Listen => 5, ReuseAddr => 1, Proto => "tcp") or die "listen: $!";
		open my $l, ">", $log or die; select((select($l), $| = 1)[0]);
		open my $p, ">", $portfile or die; print $p $s->sockport, "\n"; close $p;
		$SIG{CHLD} = "IGNORE"; $SIG{PIPE} = "IGNORE";
		while (1) {
			my $c = $s->accept or next;
			if (fork) { close $c; next }
			my $req = <$c>; exit 0 unless defined $req;
			my $from = 0;
			while (my $h = <$c>) {
				last if $h =~ /^\r?\n$/;
				$from = $1 if $h =~ /^Range:\s*bytes=(\d+)-/i;
			}
			$req =~ s/\r?\n$//; print $l "$req, from $from\n";
			$from = 0 if $from > length $d;
			my $n = length($d) - $from;
			print $c $from ? "HTTP/1.0 206 Partial Content\r\nContent-Range: bytes $from-" .
				(length($d) - 1) . "/" . length($d) . "\r\n" : "HTTP/1.0 200 OK\r\n",
				"Content-Type: audio/flac\r\nAccept-Ranges: bytes\r\n",
				"Content-Length: $n\r\nConnection: close\r\n\r\n";
			print $c substr($d, $from) unless $req =~ /^HEAD/;
			close $c; exit 0;
		}
	' "$@"
}
hpid=
case " ${ONLY:-http} " in
*" http "*)
	rm -f $T/out/http.port
	httpd $T/in.flac $T/out/http.port $T/out/httpd.log &
	hpid=$!
	sleep 3
	port=`cat $T/out/http.port 2> /dev/null || true`
	[ -n "$port" ] || echo "http: the server did not start" ;;
esac
# ONLY="wav flac": only those
for x in ${ONLY:-wav flac ogg opus mp3 http}; do
	case $x in
	mp3) f=$mp3; ref=$x ;;
	http) f=http://127.0.0.1:$port/in.flac; ref=flac ;;
	*) f=$T/in.$x; ref=$x ;;
	esac
	case $x in opus) rate=48000 ;; *) rate=44100 ;; esac
	n=`ls -l $T/ref-$ref.raw | awk '{ print $5 }'`
	# (aldump.so takes the time of each buffer at the rate of the output)
	secs=`expr $n / 4 / $rate \* 11 / 10 + 8`
	rm -rf $T/home/.config
	env _RLDN32_ROOT=$R HOME=$T/home XDG_CONFIG_HOME=$T/home/.config XDG_DATA_HOME=$T/home/.local \
		SDL_AUDIODRIVER=irix _RLDN32_LIST=$T/aldump.so:DEFAULT ALDUMP=$T/out/$x.raw \
		$A -H -V "$f" > $T/out/$x.log 2>&1 &
	pid=$!
	sleep $secs
	kill $pid
	sleep 3
	if kill -0 $pid 2> /dev/null; then echo "$x: still running, killed"; kill -9 $pid; fi
	wait $pid
	echo "$x: $secs s, exit status $?"
	egrep "^aldump:" $T/out/$x.log | sort | uniq -c
	egrep -i "error|warning|fail" $T/out/$x.log | sort | uniq -c | sort -rn | sed 8q | cut -c1-200
	if [ -s $T/out/$x.raw ]; then cmpraw $T/out/$x.raw $T/ref-$ref.raw; else echo "$x: no output file"; fi
done
if [ -n "$hpid" ]; then
	kill $hpid
	echo "http: the requests of audacious:"
	sort $T/out/httpd.log | uniq -c
fi

# RADIO=URL: an internet radio (MP3 or Ogg), through neon (HTTPS: the
# certificates of brim_libressl), for 30 s; there is no reference: the
# samples must be there, and not noise (the mean step from one sample to
# the next stays well below the mean level for music; noise, or samples
# with their bytes swapped, have it as large as the level or larger)
if [ -n "$RADIO" ]; then
	rm -rf $T/home/.config
	env _RLDN32_ROOT=$R HOME=$T/home XDG_CONFIG_HOME=$T/home/.config XDG_DATA_HOME=$T/home/.local \
		SDL_AUDIODRIVER=irix _RLDN32_LIST=$T/aldump.so:DEFAULT ALDUMP=$T/out/radio.raw \
		$A -H -V "$RADIO" > $T/out/radio.log 2>&1 &
	pid=$!
	sleep 30
	kill $pid
	sleep 3
	if kill -0 $pid 2> /dev/null; then echo "radio: still running, killed"; kill -9 $pid; fi
	wait $pid
	echo "radio: exit status $?"
	egrep "^aldump:" $T/out/radio.log | sort | uniq -c
	egrep -i "error|warning|fail|ssl|certif" $T/out/radio.log | sort | uniq -c | sort -rn | sed 8q | cut -c1-200
	egrep -i "icy-name|stream_name|Title|Playing" $T/out/radio.log | sed 4q | cut -c1-200
	if [ -s $T/out/radio.raw ]; then
		perl -we '
			local $/; open my $a, "<", $ARGV[0] or die; binmode $a; my $o = <$a>;
			my @o = unpack("n*", $o); for (@o) { $_ -= 65536 if $_ > 32767 }
			my ($nz, $lev, $step) = (0, 0, 0);
			for my $i (2 .. $#o) { next unless $o[$i]; $nz++; $lev += abs $o[$i]; $step += abs($o[$i] - $o[$i - 2]) }
			printf "radio: %d samples (%.1f s of stereo at 44.1 kHz), %d non-zero, mean level %.0f, mean step %.0f (%.2f of the level)\n",
				scalar @o, @o / 88200, $nz, $nz ? $lev / $nz : 0, $nz ? $step / $nz : 0, $lev ? $step / $lev : 0;
		' $T/out/radio.raw
	else
		echo "radio: no output file"
	fi
fi

# the GTK interface on the screen, without sound, a screenshot
if [ -n "$DISPLAY" ]; then
	rm -rf $T/home/.config
	env _RLDN32_ROOT=$R HOME=$T/home XDG_CONFIG_HOME=$T/home/.config XDG_DATA_HOME=$T/home/.local \
		SDL_AUDIODRIVER=dummy $A $T/in.flac > $T/out/gui.log 2>&1 &
	pid=$!
	sleep 45
	/usr/sbin/scrsave $T/out/gui.rgb && /usr/sbin/imgcopy -q85 $T/out/gui.rgb $T/out/gui.jpg
	rm -f $T/out/gui.rgb
	/usr/bin/X11/xwininfo -root -tree | egrep -i audacious | sed 5q
	kill $pid
	sleep 3
	if kill -0 $pid 2> /dev/null; then kill -9 $pid; fi
	egrep -i "error|critical|warning" $T/out/gui.log | sort | uniq -c | sort -rn | sed 10q | cut -c1-200
fi
