# tardist 0.9.13-1
product brim_libxrender
    id "libXrender 0.9.13 X Rendering Extension client library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            exp brim_libxrender.sw.lib
        endsubsys
        subsys hdr default
            id "headers, static library and pkg-config"
            replaces self
            prereq ( brim_libxrender.sw.lib 1 maxint )
            exp brim_libxrender.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libxrender.opt.relnotes
        endsubsys
        subsys patches
            id "MIPSpro and IRIX patches"
            replaces self
            exp brim_libxrender.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_libxrender.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libxrender.opt.dist
        endsubsys
    endimage
endproduct
