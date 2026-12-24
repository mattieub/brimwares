# tardist 1.48.11-1
product brim_pango
    id "pango 1.48.11 text layout library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared libraries (pango, pangoft2, pangocairo, pangoxft)"
            replaces self
            prereq (
                brim_glib.sw.lib 2026122321 maxint
                brim_gettext.sw.lib 2026122314 maxint
                brim_fribidi.sw.lib 2026122402 maxint
                brim_harfbuzz.sw.lib 2026122404 maxint
                brim_fontconfig.sw.lib 2026122302 maxint
                brim_freetype.sw.lib 2026121920 maxint
                brim_libxrender.sw.lib 2026121920 maxint
                brim_libxft.sw.lib 2026121921 maxint
                brim_cairo.sw.lib 2026122403 maxint
            )
            exp brim_pango.sw.lib
        endsubsys
        subsys eoe default
            id "pango-view, pango-list and pango-segmentation"
            replaces self
            prereq ( brim_pango.sw.lib 1 maxint )
            exp brim_pango.sw.eoe
        endsubsys
        subsys hdr default
            id "headers, static libraries and pkg-config files"
            replaces self
            prereq (
                brim_pango.sw.lib 1 maxint
                brim_glib.sw.hdr 2026122321 maxint
                brim_fribidi.sw.hdr 2026122402 maxint
                brim_harfbuzz.sw.hdr 2026122404 maxint
                brim_fontconfig.sw.hdr 2026122302 maxint
                brim_freetype.sw.hdr 2026121920 maxint
                brim_libxrender.sw.hdr 2026121920 maxint
                brim_libxft.sw.hdr 2026121921 maxint
                brim_cairo.sw.hdr 2026122403 maxint
                brim_x11pc.sw.hdr 2026122322 maxint
            )
            exp brim_pango.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_pango.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_pango.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_pango.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_pango.opt.dist
        endsubsys
    endimage
endproduct
