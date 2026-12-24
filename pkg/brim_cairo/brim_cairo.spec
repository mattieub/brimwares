# tardist 1.18.6-1
product brim_cairo
    id "cairo 1.18.6 2D graphics library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared libraries (libcairo, libcairo-gobject, libcairo-script-interpreter)"
            replaces self
            prereq (
                brim_pixman.sw.lib 2026122400 maxint
                brim_libpng.sw.lib 2026121702 maxint
                brim_zlib.sw.lib 2026121610 maxint
                brim_freetype.sw.lib 2026121920 maxint
                brim_fontconfig.sw.lib 2026122302 maxint
                brim_libxrender.sw.lib 2026121920 maxint
                brim_glib.sw.lib 2026122321 maxint
                brim_gettext.sw.lib 2026122314 maxint
            )
            exp brim_cairo.sw.lib
        endsubsys
        subsys hdr default
            id "headers, static libraries and pkg-config files"
            replaces self
            prereq (
                brim_cairo.sw.lib 1 maxint
                brim_pixman.sw.hdr 2026122400 maxint
                brim_libpng.sw.hdr 2026121702 maxint
                brim_zlib.sw.hdr 2026121610 maxint
                brim_freetype.sw.hdr 2026121920 maxint
                brim_fontconfig.sw.hdr 2026122302 maxint
                brim_libxrender.sw.hdr 2026121920 maxint
                brim_x11pc.sw.hdr 2026122322 maxint
                brim_glib.sw.hdr 2026122321 maxint
            )
            exp brim_cairo.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_cairo.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_cairo.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_cairo.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_cairo.opt.dist
        endsubsys
    endimage
endproduct
