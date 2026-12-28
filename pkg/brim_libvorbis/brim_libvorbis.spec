# tardist 1.3.7-1
product brim_libvorbis
    id "libvorbis 1.3.7 Vorbis audio codec libraries"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared libraries (vorbis, vorbisenc, vorbisfile)"
            replaces self
            prereq ( brim_libogg.sw.lib 2026122817 maxint )
            exp brim_libvorbis.sw.lib
        endsubsys
        subsys hdr default
            id "headers, static libraries, pkg-config and vorbis.m4"
            replaces self
            prereq (
                brim_libvorbis.sw.lib 1 maxint
                brim_libogg.sw.hdr 2026122817 maxint
            )
            exp brim_libvorbis.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libvorbis.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_libvorbis.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libvorbis.opt.dist
        endsubsys
    endimage
endproduct
