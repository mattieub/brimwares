# tardist 1.6.1-1
product brim_opus
    id "opus 1.6.1 Opus audio codec library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            exp brim_opus.sw.lib
        endsubsys
        subsys hdr default
            id "headers, static library, pkg-config and opus.m4"
            replaces self
            prereq ( brim_opus.sw.lib 1 maxint )
            exp brim_opus.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_opus.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_opus.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_opus.opt.dist
        endsubsys
    endimage
endproduct
