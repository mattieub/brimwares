# tardist 0.12-1
product brim_opusfile
    id "opusfile 0.12 Ogg Opus file library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared libraries (opusfile, opusurl)"
            replaces self
            prereq (
                brim_libogg.sw.lib 2026122817 maxint
                brim_opus.sw.lib 2026122823 maxint
            )
            exp brim_opusfile.sw.lib
        endsubsys
        subsys hdr default
            id "header, static libraries and pkg-config"
            replaces self
            prereq (
                brim_opusfile.sw.lib 1 maxint
                brim_libogg.sw.hdr 2026122817 maxint
                brim_opus.sw.hdr 2026122823 maxint
            )
            exp brim_opusfile.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_opusfile.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_opusfile.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_opusfile.opt.dist
        endsubsys
    endimage
endproduct
