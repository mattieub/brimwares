/* dec16: decode an Ogg Vorbis (vorbisfile, ov_read) or Ogg Opus
   (opusfile, op_read) file to raw signed 16-bit big-endian samples on
   stdout: a reference for the test of Audacious, independent of it. */
#include <stdio.h>
#include <string.h>
#include <vorbis/vorbisfile.h>
#include <opusfile.h>

int main (int argc, char **argv)
{
	static char buf[65536];
	static float pcm[11520];
	const char *f;
	size_t l;
	long n;
	int sec, e, i;
	if (argc != 2)
		return fprintf (stderr, "usage: dec16 FILE.ogg|FILE.opus\n"), 2;
	f = argv[1];
	l = strlen (f);
	if (l > 5 && !strcmp (f + l - 5, ".opus")) {
		OggOpusFile *of = op_open_file (f, &e);
		if (of == NULL)
			return fprintf (stderr, "dec16: opus open %d\n", e), 1;
		/* op_read_float, rounded here: op_read would dither */
		while ((n = op_read_float (of, pcm, 11520, NULL)) > 0) {
			int ch = op_channel_count (of, -1);
			for (i = 0; i < n * ch; i++) {
				float x = pcm[i] * 32768.0f;
				int v = (int) (x < 0 ? x - 0.5f : x + 0.5f);
				if (v > 32767)
					v = 32767;
				if (v < -32768)
					v = -32768;
				buf[2 * i] = (char) ((v >> 8) & 0xff);
				buf[2 * i + 1] = (char) (v & 0xff);
			}
			fwrite (buf, 2, (size_t) (n * ch), stdout);
		}
		op_free (of);
		return n < 0;
	} else {
		OggVorbis_File vf;
		if ((e = ov_fopen (f, &vf)) != 0)
			return fprintf (stderr, "dec16: vorbis open %d\n", e), 1;
		/* big-endian, 16 bits, signed */
		while ((n = ov_read (&vf, buf, sizeof buf, 1, 2, 1, &sec)) != 0) {
			if (n == OV_HOLE)
				continue;
			if (n < 0)
				return fprintf (stderr, "dec16: vorbis read %ld\n", n), 1;
			fwrite (buf, 1, (size_t) n, stdout);
		}
		ov_clear (&vf);
		return 0;
	}
}
