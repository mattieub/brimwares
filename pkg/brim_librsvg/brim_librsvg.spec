# tardist 2.40.21-1
product brim_librsvg
    id "librsvg 2.40.21 SVG rendering library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library and the SVG loader of gdk-pixbuf"
            replaces self
            prereq (
                brim_libcroco.sw.lib 2026122412 maxint
                brim_libxml2.sw.lib 2026122322 maxint
                brim_glib.sw.lib 2026122407 maxint
                brim_gettext.sw.lib 2026122314 maxint
                brim_cairo.sw.lib 2026122403 maxint
                brim_pango.sw.lib 2026122404 maxint
                brim_harfbuzz.sw.lib 2026122404 maxint
                brim_fontconfig.sw.lib 2026122302 maxint
                brim_freetype.sw.lib 2026121920 maxint
                brim_libpng.sw.lib 2026121702 maxint
                brim_gdk_pixbuf.sw.lib 2026122402 maxint
            )
            exp brim_librsvg.sw.lib
        endsubsys
        subsys eoe default
            id "rsvg-convert and rsvg-view-3"
            replaces self
            prereq (
                brim_librsvg.sw.lib 1 maxint
                brim_gtk3.sw.lib 2026122411 maxint
            )
            exp brim_librsvg.sw.eoe
        endsubsys
        subsys hdr default
            id "headers, static library, pkg-config file"
            replaces self
            prereq (
                brim_librsvg.sw.lib 1 maxint
                brim_glib.sw.hdr 2026122407 maxint
                brim_cairo.sw.hdr 2026122403 maxint
                brim_gdk_pixbuf.sw.hdr 2026122402 maxint
            )
            exp brim_librsvg.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_librsvg.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_librsvg.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_librsvg.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_librsvg.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_librsvg.opt.dist
        endsubsys
    endimage
endproduct
