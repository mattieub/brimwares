# tardist 1.5.0-1
product brim_flac
    id "FLAC 1.5.0 Free Lossless Audio Codec"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            prereq ( brim_libogg.sw.lib 2026122817 maxint )
            exp brim_flac.sw.lib
        endsubsys
        subsys eoe default
            id "flac and metaflac"
            replaces self
            prereq ( brim_flac.sw.lib 1 maxint )
            exp brim_flac.sw.eoe
        endsubsys
        subsys hdr default
            id "headers, static library, pkg-config and libFLAC.m4"
            replaces self
            prereq (
                brim_flac.sw.lib 1 maxint
                brim_libogg.sw.hdr 2026122817 maxint
            )
            exp brim_flac.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_flac.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_flac.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_flac.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_flac.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_flac.opt.dist
        endsubsys
    endimage
endproduct
