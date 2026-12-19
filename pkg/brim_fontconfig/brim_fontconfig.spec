# tardist 2.15.0-1
product brim_fontconfig
    id "fontconfig 2.15.0 font configuration and matching library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library and its configuration"
            replaces self
            prereq (
                brim_freetype.sw.lib 2026121920 maxint
                brim_expat.sw.lib 2026121622 maxint
            )
            exp brim_fontconfig.sw.lib
        endsubsys
        subsys eoe default
            id "fc-cache, fc-list, fc-match and the other programs"
            replaces self
            prereq ( brim_fontconfig.sw.lib 1 maxint )
            exp brim_fontconfig.sw.eoe
        endsubsys
        subsys hdr default
            id "headers, static library and pkg-config"
            replaces self
            prereq (
                brim_fontconfig.sw.lib 1 maxint
                brim_freetype.sw.hdr 2026121920 maxint
                brim_expat.sw.hdr 2026121622 maxint
            )
            exp brim_fontconfig.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_fontconfig.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_fontconfig.opt.relnotes
        endsubsys
        subsys patches
            id "MIPSpro and IRIX patches"
            replaces self
            exp brim_fontconfig.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_fontconfig.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_fontconfig.opt.dist
        endsubsys
    endimage
endproduct
