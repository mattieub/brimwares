# tardist 2.15.0-1
product brim_freetype
    id "FreeType 2.15.0 font engine library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            prereq (
                brim_zlib.sw.lib 2026121610 maxint
                brim_bzip2.sw.lib 1 maxint
                brim_libpng.sw.lib 2026121702 maxint
            )
            exp brim_freetype.sw.lib
        endsubsys
        subsys hdr default
            id "headers, static library, pkg-config and freetype-config"
            replaces self
            prereq (
                brim_freetype.sw.lib 1 maxint
                brim_zlib.sw.hdr 2026121610 maxint
                brim_bzip2.sw.hdr 1 maxint
                brim_libpng.sw.hdr 2026121702 maxint
            )
            exp brim_freetype.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_freetype.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_freetype.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_freetype.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_freetype.opt.dist
        endsubsys
    endimage
endproduct
