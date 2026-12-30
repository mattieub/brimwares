# tardist 1.2.9-1
product brim_wv
    id "wv 1.2.9 library and programs for Microsoft Word documents"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library libwv-1.2"
            replaces self
            prereq (
                brim_libgsf.sw.lib 2026123012 maxint
                brim_glib.sw.lib 2026122407 maxint
                brim_gettext.sw.lib 2026122314 maxint
                brim_libxml2.sw.lib 2026122322 maxint
                brim_libpng.sw.lib 2026121702 maxint
                brim_zlib.sw.lib 2026121610 maxint
            )
            exp brim_wv.sw.lib
        endsubsys
        subsys eoe default
            id "wvWare, wvSummary, wvRTF and the conversion scripts"
            replaces self
            prereq ( brim_wv.sw.lib 1 maxint )
            exp brim_wv.sw.eoe
        endsubsys
        subsys hdr default
            id "header and pkg-config file"
            replaces self
            prereq (
                brim_wv.sw.lib 1 maxint
                brim_libgsf.sw.hdr 2026123012 maxint
                brim_libpng.sw.hdr 2026121702 maxint
                brim_zlib.sw.hdr 2026121610 maxint
            )
            exp brim_wv.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_wv.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_wv.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_wv.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_wv.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_wv.opt.dist
        endsubsys
    endimage
endproduct
