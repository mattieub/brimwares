# tardist 1.0.9-1
product brim_gmtk
    id "gmtk 1.0.9 media player toolkit (gnome-mplayer)"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared libraries and translations"
            replaces self
            prereq (
                brim_glib.sw.lib 2026122407 maxint
                brim_gettext.sw.lib 2026122314 maxint
                brim_gtk3.sw.lib 2026122411 maxint
                brim_cairo.sw.lib 2026122403 maxint
                brim_pango.sw.lib 2026122404 maxint
                brim_harfbuzz.sw.lib 2026122404 maxint
                brim_atk.sw.lib 2026122402 maxint
                brim_gdk_pixbuf.sw.lib 2026122402 maxint
            )
            exp brim_gmtk.sw.lib
        endsubsys
        subsys hdr default
            id "headers and pkg-config files"
            replaces self
            prereq (
                brim_gmtk.sw.lib 1 maxint
                brim_glib.sw.hdr 2026122407 maxint
                brim_gtk3.sw.hdr 2026122411 maxint
            )
            exp brim_gmtk.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_gmtk.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_gmtk.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_gmtk.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_gmtk.opt.dist
        endsubsys
    endimage
endproduct
