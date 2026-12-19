# tardist 2.3.9-1
product brim_libxft
    id "libXft 2.3.9 X FreeType library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            prereq (
                brim_libxrender.sw.lib 2026121920 maxint
                brim_fontconfig.sw.lib 2026121920 maxint
                brim_freetype.sw.lib 2026121920 maxint
            )
            exp brim_libxft.sw.lib
        endsubsys
        subsys hdr default
            id "headers, static library and pkg-config"
            replaces self
            prereq (
                brim_libxft.sw.lib 1 maxint
                brim_libxrender.sw.hdr 2026121920 maxint
                brim_fontconfig.sw.hdr 2026121920 maxint
                brim_freetype.sw.hdr 2026121920 maxint
            )
            exp brim_libxft.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_libxft.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libxft.opt.relnotes
        endsubsys
        subsys patches
            id "MIPSpro and IRIX patches"
            replaces self
            exp brim_libxft.opt.patches
        endsubsys
        subsys src
            id "original source code and test program"
            replaces self
            exp brim_libxft.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libxft.opt.dist
        endsubsys
    endimage
endproduct
