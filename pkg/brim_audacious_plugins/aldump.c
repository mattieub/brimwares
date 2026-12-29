/* aldump.c: for audtest.sh only. Loaded first by rld (_RLDN32_LIST),
 * it takes the place of alWriteFrames() of the Audio Library: the frames
 * that the irix driver of SDL gives the device are written to the file
 * $ALDUMP instead of being played (nothing is heard), and each call
 * takes the time its frames would take to play at the rate of the
 * output, as the real one does once the queue of the port is full.
 * The port itself is opened and closed by the real Audio Library. */
#include <dmedia/audio.h>
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

static int fd = -1;
static double rate;

int alWriteFrames(ALport p, void *buf, int n)
{
    ALconfig c;
    ALpv pv;
    int ch, w;
    size_t len;

    c = alGetConfig(p);
    if (c == 0)
        return -1;
    ch = alGetChannels(c);
    w = alGetWidth(c);              /* AL_SAMPLE_8: 1, AL_SAMPLE_16: 2 */
    alFreeConfig(c);
    if (fd < 0) {
        const char *f = getenv("ALDUMP");

        if (f == NULL ||
            (fd = open(f, O_WRONLY | O_CREAT | O_TRUNC, 0644)) < 0) {
            fprintf(stderr, "aldump: cannot write $ALDUMP\n");
            _exit(99);
        }
        pv.param = AL_RATE;
        if (alGetParams(AL_DEFAULT_OUTPUT, &pv, 1) < 0 || pv.sizeOut < 0)
            rate = 44100.0;
        else
            rate = alFixedToDouble(pv.value.ll);
        fprintf(stderr, "aldump: %d channels, %d bytes, output at %g Hz\n",
                ch, w, rate);
    }
    len = (size_t)n * ch * w;
    if (write(fd, buf, len) != (ssize_t)len) {
        fprintf(stderr, "aldump: write failed\n");
        _exit(99);
    }
    usleep((useconds_t)(n * 1000000.0 / rate));
    return 0;
}
