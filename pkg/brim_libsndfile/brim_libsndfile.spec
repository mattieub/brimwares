# tardist 1.2.2-1
product brim_libsndfile
    id "libsndfile 1.2.2 sampled sound file library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            prereq (
                brim_libogg.sw.lib 2026122817 maxint
                brim_libvorbis.sw.lib 2026122821 maxint
                brim_flac.sw.lib 2026122902 maxint
                brim_opus.sw.lib 2026122823 maxint
            )
            exp brim_libsndfile.sw.lib
        endsubsys
        subsys eoe default
            id "sndfile-info, sndfile-convert and the other commands"
            replaces self
            prereq ( brim_libsndfile.sw.lib 1 maxint )
            exp brim_libsndfile.sw.eoe
        endsubsys
        subsys hdr default
            id "headers, static library and pkg-config"
            replaces self
            prereq (
                brim_libsndfile.sw.lib 1 maxint
                brim_libogg.sw.hdr 2026122817 maxint
                brim_libvorbis.sw.hdr 2026122821 maxint
                brim_flac.sw.hdr 2026122902 maxint
                brim_opus.sw.hdr 2026122823 maxint
            )
            exp brim_libsndfile.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_libsndfile.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libsndfile.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_libsndfile.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_libsndfile.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libsndfile.opt.dist
        endsubsys
    endimage
endproduct
