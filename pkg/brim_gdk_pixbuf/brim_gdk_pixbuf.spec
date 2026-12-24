# tardist 2.44.8-1
product brim_gdk_pixbuf
    id "gdk-pixbuf 2.44.8 image loading library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library (PNG, JPEG and GIF loaders built in), gdk-pixbuf-query-loaders"
            replaces self
            prereq (
                brim_glib.sw.lib 2026122321 maxint
                brim_libpng.sw.lib 2026121702 maxint
                brim_libjpeg.sw.lib 2026121702 maxint
                brim_gettext.sw.lib 2026122314 maxint
                brim_shared_mime_info.sw.eoe 2026122402 maxint
            )
            exp brim_gdk_pixbuf.sw.lib
        endsubsys
        subsys eoe default
            id "gdk-pixbuf-csource and gdk-pixbuf-pixdata"
            replaces self
            prereq ( brim_gdk_pixbuf.sw.lib 1 maxint )
            exp brim_gdk_pixbuf.sw.eoe
        endsubsys
        subsys hdr default
            id "headers, static library and pkg-config file"
            replaces self
            prereq (
                brim_gdk_pixbuf.sw.lib 1 maxint
                brim_glib.sw.hdr 2026122321 maxint
                brim_libpng.sw.hdr 2026121702 maxint
                brim_libjpeg.sw.hdr 2026121702 maxint
                brim_shared_mime_info.sw.hdr 2026122402 maxint
            )
            exp brim_gdk_pixbuf.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_gdk_pixbuf.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_gdk_pixbuf.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_gdk_pixbuf.opt.dist
        endsubsys
    endimage
endproduct
