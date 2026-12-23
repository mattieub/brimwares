# tardist 0.46.4-1
product brim_pixman
    id "pixman 0.46.4 pixel manipulation library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            exp brim_pixman.sw.lib
        endsubsys
        subsys hdr default
            id "headers, static library and pkg-config file"
            replaces self
            prereq ( brim_pixman.sw.lib 1 maxint )
            exp brim_pixman.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_pixman.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_pixman.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_pixman.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_pixman.opt.dist
        endsubsys
    endimage
endproduct
