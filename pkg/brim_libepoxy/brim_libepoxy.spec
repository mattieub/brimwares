# tardist 1.5.10-1
product brim_libepoxy
    id "libepoxy 1.5.10 OpenGL function pointer library (GLX)"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            exp brim_libepoxy.sw.lib
        endsubsys
        subsys hdr default
            id "headers and pkg-config file"
            replaces self
            prereq (
                brim_libepoxy.sw.lib 1 maxint
                brim_x11pc.sw.hdr 2026122322 maxint
            )
            exp brim_libepoxy.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libepoxy.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_libepoxy.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_libepoxy.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libepoxy.opt.dist
        endsubsys
    endimage
endproduct
