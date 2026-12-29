# tardist 3.50.14-2
product brim_mtpaint
    id "mtPaint 3.50.14 painting program (GTK 3)"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "mtpaint, its icon and translations"
            replaces self
            prereq (
                brim_gtk3.sw.lib 2026122418 maxint
                brim_glib.sw.lib 2026122407 maxint
                brim_gettext.sw.lib 2026122314 maxint
                brim_libiconv.sw.lib 2026121423 maxint
                brim_cairo.sw.lib 2026122403 maxint
                brim_pango.sw.lib 2026122820 maxint
                brim_harfbuzz.sw.lib 2026122820 maxint
                brim_atk.sw.lib 2026122402 maxint
                brim_gdk_pixbuf.sw.lib 2026122402 maxint
                brim_freetype.sw.lib 2026121920 maxint
                brim_lcms2.sw.lib 2026122907 maxint
                brim_libtiff.sw.lib 2026122907 maxint
                brim_libjpeg.sw.lib 2026121702 maxint
                brim_libpng.sw.lib 2026121702 maxint
                brim_zlib.sw.lib 2026121610 maxint
            )
            exp brim_mtpaint.sw.eoe
        endsubsys
        subsys desktop default
            id "desktop icon and Icon Catalog links"
            replaces self
            prereq ( brim_mtpaint.sw.eoe 1 maxint )
            exp brim_mtpaint.sw.desktop
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_mtpaint.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_mtpaint.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_mtpaint.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_mtpaint.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_mtpaint.opt.dist
        endsubsys
    endimage
endproduct
