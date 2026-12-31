# tardist 0.10.63-2
product brim_goffice
    id "GOffice 0.10.63 document utilities and charts (GTK 3)"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library, plot plugins and translations"
            replaces self
            prereq (
                brim_glib.sw.lib 2026122407 maxint
                brim_gettext.sw.lib 2026122314 maxint
                brim_libgsf.sw.lib 2026123012 maxint
                brim_libxml2.sw.lib 2026122322 maxint
                brim_libxslt.sw.lib 2026123009 maxint
                brim_gtk3.sw.lib 2026122418 maxint
                brim_pango.sw.lib 2026122820 maxint
                brim_harfbuzz.sw.lib 2026122820 maxint
                brim_cairo.sw.lib 2026122403 maxint
                brim_atk.sw.lib 2026122402 maxint
                brim_gdk_pixbuf.sw.lib 2026122402 maxint
            )
            exp brim_goffice.sw.lib
        endsubsys
        subsys hdr default
            id "headers, pkg-config and reference manual"
            replaces self
            prereq (
                brim_goffice.sw.lib 1 maxint
                brim_glib.sw.hdr 2026122407 maxint
                brim_libgsf.sw.hdr 2026123012 maxint
                brim_libxml2.sw.hdr 2026122322 maxint
                brim_libxslt.sw.hdr 2026123009 maxint
                brim_gtk3.sw.hdr 2026122418 maxint
                brim_pango.sw.hdr 2026122820 maxint
                brim_cairo.sw.hdr 2026122403 maxint
            )
            exp brim_goffice.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_goffice.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_goffice.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_goffice.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_goffice.opt.dist
        endsubsys
    endimage
endproduct
