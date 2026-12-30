# tardist 1.14.62-1
product brim_libgsf
    id "libgsf 1.14.62 structured file library (OLE2, ZIP, ODF)"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library and translations"
            replaces self
            prereq (
                brim_glib.sw.lib 2026122407 maxint
                brim_libxml2.sw.lib 2026122322 maxint
                brim_zlib.sw.lib 2026121610 maxint
                brim_bzip2.sw.lib 1 maxint
                brim_gettext.sw.lib 2026122314 maxint
            )
            exp brim_libgsf.sw.lib
        endsubsys
        subsys eoe default
            id "gsf, gsf-vba-dump, gsf-office-thumbnailer"
            replaces self
            prereq (
                brim_libgsf.sw.lib 1 maxint
                brim_gdk_pixbuf.sw.lib 2026122402 maxint
            )
            exp brim_libgsf.sw.eoe
        endsubsys
        subsys hdr default
            id "headers and pkg-config"
            replaces self
            prereq (
                brim_libgsf.sw.lib 1 maxint
                brim_glib.sw.hdr 2026122407 maxint
                brim_libxml2.sw.hdr 2026122322 maxint
            )
            exp brim_libgsf.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_libgsf.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libgsf.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_libgsf.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_libgsf.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libgsf.opt.dist
        endsubsys
    endimage
endproduct
