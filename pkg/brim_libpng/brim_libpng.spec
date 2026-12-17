# tardist 1.6.59-1
product brim_libpng
    id "libpng 1.6.59 PNG reference library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            prereq ( brim_zlib.sw.lib 2026121610 maxint )
            exp brim_libpng.sw.lib
        endsubsys
        subsys eoe default
            id "pngfix and png-fix-itxt"
            replaces self
            prereq ( brim_libpng.sw.lib 1 maxint )
            exp brim_libpng.sw.eoe
        endsubsys
        subsys hdr default
            id "headers, static library, pkg-config and libpng-config"
            replaces self
            prereq (
                brim_libpng.sw.lib 1 maxint
                brim_zlib.sw.hdr 2026121610 maxint
            )
            exp brim_libpng.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_libpng.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libpng.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_libpng.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_libpng.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libpng.opt.dist
        endsubsys
    endimage
endproduct
