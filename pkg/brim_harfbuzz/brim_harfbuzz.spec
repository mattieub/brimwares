# tardist 2.4.0-1
product brim_harfbuzz
    id "HarfBuzz 2.4.0 OpenType text shaping engine"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared libraries (harfbuzz, harfbuzz-subset)"
            replaces self
            prereq (
                brim_glib.sw.lib 2026122321 maxint
                brim_freetype.sw.lib 2026121920 maxint
                brim_gettext.sw.lib 2026122314 maxint
            )
            exp brim_harfbuzz.sw.lib
        endsubsys
        subsys eoe default
            id "hb-shape, hb-subset and hb-ot-shape-closure"
            replaces self
            prereq ( brim_harfbuzz.sw.lib 1 maxint )
            exp brim_harfbuzz.sw.eoe
        endsubsys
        subsys hdr default
            id "headers, static libraries, pkg-config and CMake files"
            replaces self
            prereq (
                brim_harfbuzz.sw.lib 1 maxint
                brim_glib.sw.hdr 2026122321 maxint
                brim_freetype.sw.hdr 2026121920 maxint
            )
            exp brim_harfbuzz.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_harfbuzz.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_harfbuzz.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_harfbuzz.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_harfbuzz.opt.dist
        endsubsys
    endimage
endproduct
