#!/bin/sh
# audtest.sh [FILE.mp3]: the staged Audacious (brim_audacious + brim_audacious_plugins,
# with brim_flac and brim_libsndfile staged), before its installation.
# Audacious looks for its plugins and data only in the paths built into
# libaudcore (/usr/brimbelle/lib32/audacious, /usr/brimbelle/share/audacious:
# on IRIX it cannot find its own path, to relocate them): for this test
# only, a copy of libaudcore.so.6, first in the root path of rld, has
# them replaced by two paths of the same length, links to the stages.
# 1. headless (-H -q), the SDL output into a file (SDL_AUDIODRIVER=disk):
#    a test signal in WAV (sndfile plugin), FLAC, Ogg Vorbis, Ogg Opus,
#    and an MP3, compared with the decoders of brimbelle;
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
R=$T/root:$S/brim_audacious:$S/brim_audacious_plugins:$S/brim_flac:$S/brim_libsndfile:/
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
for x in wav flac ogg opus mp3; do
	if [ $x = mp3 ]; then f=$mp3; else f=$T/in.$x; fi
	case $x in opus) rate=48000 ;; *) rate=44100 ;; esac
	n=`ls -l $T/ref-$x.raw | awk '{ print $5 }'`
	# (the disk output of SDL runs a little slower than real time)
	secs=`expr $n / 4 / $rate \* 11 / 10 + 8`
	rm -rf $T/home/.config
	env _RLDN32_ROOT=$R HOME=$T/home XDG_CONFIG_HOME=$T/home/.config XDG_DATA_HOME=$T/home/.local \
		SDL_AUDIODRIVER=disk SDL_DISKAUDIOFILE=$T/out/$x.raw \
		$A -H -V "$f" > $T/out/$x.log 2>&1 &
	pid=$!
	sleep $secs
	kill $pid
	sleep 3
	if kill -0 $pid 2> /dev/null; then echo "$x: still running, killed"; kill -9 $pid; fi
	wait $pid
	echo "$x: $secs s, exit status $?"
	egrep -i "error|warning|fail" $T/out/$x.log | sort | uniq -c | sort -rn | sed 8q | cut -c1-200
	if [ -s $T/out/$x.raw ]; then cmpraw $T/out/$x.raw $T/ref-$x.raw; else echo "$x: no output file"; fi
done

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
