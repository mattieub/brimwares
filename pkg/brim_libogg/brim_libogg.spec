# tardist 1.3.6-1
product brim_libogg
    id "libogg 1.3.6 Ogg bitstream library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            exp brim_libogg.sw.lib
        endsubsys
        subsys hdr default
            id "headers, static library, pkg-config and ogg.m4"
            replaces self
            prereq ( brim_libogg.sw.lib 1 maxint )
            exp brim_libogg.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libogg.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_libogg.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libogg.opt.dist
        endsubsys
    endimage
endproduct
