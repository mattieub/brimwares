# tardist 1.4-1
product brim_zlib
    id "zlib 1.4 Compression Library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared libraries"
            replaces self
            exp brim_zlib.sw.lib
        endsubsys
        subsys hdr default
            id "header files and static library"
            replaces self
            prereq ( brim_zlib.sw.lib 1 maxint )
            exp brim_zlib.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_zlib.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_zlib.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_zlib.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_zlib.opt.dist
        endsubsys
    endimage
endproduct
