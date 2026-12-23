# tardist 1.0-1
product brim_x11pc
    id "pkg-config files for the X11 libraries of IRIX"
    image sw
        id "software"
        version 1
        order 9999
        subsys hdr default
            id "x11.pc, xext.pc and xi.pc (libX11, libXext and libXi of IRIX)"
            replaces self
            prereq ( x_dev.sw.dev 1289662620 maxint )
            exp brim_x11pc.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_x11pc.opt.relnotes
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_x11pc.opt.dist
        endsubsys
    endimage
endproduct
