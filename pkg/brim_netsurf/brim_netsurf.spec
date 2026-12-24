# tardist 3.11-3
product brim_netsurf
    id "NetSurf 3.11 web browser (framebuffer and GTK 3 frontends)"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "NetSurf web browser, framebuffer frontend on SDL (netsurf-fb)"
            replaces self
            prereq (
                brim_curl.sw.lib 2026121614 maxint
                brim_expat.sw.lib 2026121622 maxint
                brim_libiconv.sw.lib 2026121423 maxint
                brim_libjpeg.sw.lib 2026121702 maxint
                brim_libpng.sw.lib 2026121702 maxint
                brim_libressl.sw.lib 2026121611 maxint
                brim_sdl12compat.sw.lib 2026121819 maxint
                brim_sdl2.sw.lib 2026121820 maxint
                brim_zlib.sw.lib 2026121610 maxint
            )
            exp brim_netsurf.sw.eoe
        endsubsys
        subsys gtk default
            id "NetSurf web browser, GTK 3 frontend (netsurf-gtk3)"
            replaces self
            prereq (
                brim_adwaita_icon_theme.sw.eoe 2026122412 maxint
                brim_atk.sw.lib 2026122402 maxint
                brim_cairo.sw.lib 2026122403 maxint
                brim_curl.sw.lib 2026121614 maxint
                brim_expat.sw.lib 2026121622 maxint
                brim_gdk_pixbuf.sw.lib 2026122402 maxint
                brim_gettext.sw.lib 2026122314 maxint
                brim_glib.sw.lib 2026122407 maxint
                brim_gtk3.sw.lib 2026122411 maxint
                brim_harfbuzz.sw.lib 2026122404 maxint
                brim_libiconv.sw.lib 2026121423 maxint
                brim_libjpeg.sw.lib 2026121702 maxint
                brim_libpng.sw.lib 2026121702 maxint
                brim_libressl.sw.lib 2026121611 maxint
                brim_librsvg.sw.lib 2026122413 maxint
                brim_pango.sw.lib 2026122404 maxint
                brim_zlib.sw.lib 2026121610 maxint
            )
            exp brim_netsurf.sw.gtk
        endsubsys
        subsys desktop default
            id "desktop icons and Icon Catalog links"
            replaces self
            prereq ( brim_netsurf.sw.eoe 1 maxint brim_netsurf.sw.gtk 1 maxint )
            exp brim_netsurf.sw.desktop
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_netsurf.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_netsurf.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_netsurf.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_netsurf.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_netsurf.opt.dist
        endsubsys
    endimage
endproduct
