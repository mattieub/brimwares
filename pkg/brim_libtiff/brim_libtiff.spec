# tardist 4.7.2-1
product brim_libtiff
    id "libtiff 4.7.2 TIFF library and tools"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            prereq (
                brim_zlib.sw.lib 2026121610 maxint
                brim_libjpeg.sw.lib 2026121702 maxint
                brim_xz.sw.lib 2026121303 maxint
            )
            exp brim_libtiff.sw.lib
        endsubsys
        subsys eoe default
            id "tiffinfo, tiffcp, tiff2pdf and the other tools"
            replaces self
            prereq ( brim_libtiff.sw.lib 1 maxint )
            exp brim_libtiff.sw.eoe
        endsubsys
        subsys hdr default
            id "headers, static library and pkg-config"
            replaces self
            prereq (
                brim_libtiff.sw.lib 1 maxint
                brim_zlib.sw.hdr 2026121610 maxint
                brim_libjpeg.sw.hdr 2026121702 maxint
                brim_xz.sw.hdr 2026121303 maxint
            )
            exp brim_libtiff.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_libtiff.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libtiff.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_libtiff.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_libtiff.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libtiff.opt.dist
        endsubsys
    endimage
endproduct
