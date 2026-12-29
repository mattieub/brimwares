# tardist 2.20-1
product brim_lcms2
    id "Little CMS 2.20 colour management library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            exp brim_lcms2.sw.lib
        endsubsys
        subsys eoe default
            id "transicc, linkicc, psicc, tificc, jpgicc"
            replaces self
            prereq (
                brim_lcms2.sw.lib 1 maxint
                brim_libtiff.sw.lib 2026122907 maxint
                brim_libjpeg.sw.lib 2026121702 maxint
                brim_zlib.sw.lib 2026121610 maxint
            )
            exp brim_lcms2.sw.eoe
        endsubsys
        subsys hdr default
            id "headers, static library and pkg-config"
            replaces self
            prereq ( brim_lcms2.sw.lib 1 maxint )
            exp brim_lcms2.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_lcms2.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_lcms2.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_lcms2.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_lcms2.opt.dist
        endsubsys
    endimage
endproduct
