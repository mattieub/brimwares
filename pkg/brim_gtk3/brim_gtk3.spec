# tardist 3.24.52-2
product brim_gtk3
    id "GTK 3.24.52 graphical toolkit (X11)"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared libraries, input method and print modules, settings schemas, translations"
            replaces self
            prereq (
                brim_glib.sw.lib 2026122407 maxint
                brim_glib.sw.eoe 2026122407 maxint
                brim_gettext.sw.lib 2026122314 maxint
                brim_cairo.sw.lib 2026122403 maxint
                brim_pango.sw.lib 2026122404 maxint
                brim_harfbuzz.sw.lib 2026122404 maxint
                brim_fribidi.sw.lib 2026122402 maxint
                brim_atk.sw.lib 2026122402 maxint
                brim_libepoxy.sw.lib 2026122403 maxint
                brim_gdk_pixbuf.sw.lib 2026122402 maxint
                brim_fontconfig.sw.lib 2026122302 maxint
                brim_freetype.sw.lib 2026121920 maxint
                brim_libxrender.sw.lib 2026121920 maxint
            )
            exp brim_gtk3.sw.lib
        endsubsys
        subsys eoe default
            id "gtk-builder-tool, gtk-launch, gtk-query-settings, gtk-update-icon-cache, gtk-encode-symbolic-svg"
            replaces self
            prereq ( brim_gtk3.sw.lib 1 maxint )
            exp brim_gtk3.sw.eoe
        endsubsys
        subsys demos default
            id "gtk3-demo, gtk3-widget-factory, gtk3-icon-browser"
            replaces self
            prereq ( brim_gtk3.sw.lib 1 maxint )
            exp brim_gtk3.sw.demos
        endsubsys
        subsys hdr default
            id "headers, static libraries and pkg-config files"
            replaces self
            prereq (
                brim_gtk3.sw.lib 1 maxint
                brim_glib.sw.hdr 2026122407 maxint
                brim_cairo.sw.hdr 2026122403 maxint
                brim_pango.sw.hdr 2026122404 maxint
                brim_harfbuzz.sw.hdr 2026122404 maxint
                brim_fribidi.sw.hdr 2026122402 maxint
                brim_atk.sw.hdr 2026122402 maxint
                brim_libepoxy.sw.hdr 2026122403 maxint
                brim_gdk_pixbuf.sw.hdr 2026122402 maxint
                brim_fontconfig.sw.hdr 2026122302 maxint
                brim_freetype.sw.hdr 2026121920 maxint
                brim_x11pc.sw.hdr 2026122322 maxint
            )
            exp brim_gtk3.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_gtk3.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_gtk3.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_gtk3.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_gtk3.opt.dist
        endsubsys
    endimage
endproduct
