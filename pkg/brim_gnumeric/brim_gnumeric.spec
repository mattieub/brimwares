# tardist 1.12.63-1
product brim_gnumeric
    id "Gnumeric 1.12.63 spreadsheet (GTK 3)"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "gnumeric, ssconvert, ssindex, ssgrep, ssdiff, plugins"
            replaces self
            prereq (
                brim_goffice.sw.lib 2026123111 maxint
                brim_libgsf.sw.lib 2026123012 maxint
                brim_libxml2.sw.lib 2026122322 maxint
                brim_gtk3.sw.lib 2026122418 maxint
                brim_glib.sw.lib 2026122407 maxint
                brim_glib.sw.eoe 2026122407 maxint
                brim_gettext.sw.lib 2026122314 maxint
                brim_zlib.sw.lib 2026121610 maxint
                brim_pango.sw.lib 2026122820 maxint
                brim_harfbuzz.sw.lib 2026122820 maxint
                brim_fribidi.sw.lib 2026122402 maxint
                brim_cairo.sw.lib 2026122403 maxint
                brim_atk.sw.lib 2026122402 maxint
                brim_gdk_pixbuf.sw.lib 2026122402 maxint
            )
            exp brim_gnumeric.sw.eoe
        endsubsys
        subsys desktop default
            id "desktop icon and Icon Catalog link"
            replaces self
            prereq ( brim_gnumeric.sw.eoe 1 maxint )
            exp brim_gnumeric.sw.desktop
        endsubsys
        subsys hdr
            id "headers and pkg-config file of libspreadsheet"
            replaces self
            prereq (
                brim_gnumeric.sw.eoe 1 maxint
                brim_goffice.sw.hdr 2026123111 maxint
                brim_libgsf.sw.hdr 2026123012 maxint
                brim_libxml2.sw.hdr 2026122322 maxint
                brim_gtk3.sw.hdr 2026122418 maxint
                brim_glib.sw.hdr 2026122407 maxint
            )
            exp brim_gnumeric.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_gnumeric.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_gnumeric.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_gnumeric.opt.patches
        endsubsys
        subsys src
            id "source code, sstest.sh, mkfti.pl and gnumeric.ftr"
            replaces self
            exp brim_gnumeric.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_gnumeric.opt.dist
        endsubsys
    endimage
endproduct
