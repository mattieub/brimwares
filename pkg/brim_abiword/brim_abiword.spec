# tardist 3.0.8-1
product brim_abiword
    id "AbiWord 3.0.8 word processor (GTK 3)"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "abiword, libabiword, its plugins and data"
            replaces self
            prereq (
                brim_gtk3.sw.lib 2026122418 maxint
                brim_glib.sw.lib 2026122407 maxint
                brim_gettext.sw.lib 2026122314 maxint
                brim_cairo.sw.lib 2026122403 maxint
                brim_pango.sw.lib 2026122820 maxint
                brim_atk.sw.lib 2026122402 maxint
                brim_gdk_pixbuf.sw.lib 2026122402 maxint
                brim_librsvg.sw.lib 2026122911 maxint
                brim_libgsf.sw.lib 2026123012 maxint
                brim_wv.sw.lib 2026123015 maxint
                brim_libxslt.sw.lib 2026123009 maxint
                brim_libxml2.sw.lib 2026122322 maxint
                brim_enchant.sw.lib 2026123016 maxint
                brim_goffice.sw.lib 2026123103 maxint
                brim_fribidi.sw.lib 2026122402 maxint
                brim_libjpeg.sw.lib 2026121702 maxint
                brim_libpng.sw.lib 2026121702 maxint
                brim_zlib.sw.lib 2026121610 maxint
                brim_harfbuzz.sw.lib 2026122820 maxint
                brim_fontconfig.sw.lib 2026122302 maxint
                brim_readline.sw.lib 2026121922 maxint
                brim_libgcrypt.sw.lib 2026123001 maxint
                brim_libgpg_error.sw.lib 2026122923 maxint
            )
            exp brim_abiword.sw.eoe
        endsubsys
        subsys desktop default
            id "desktop icon and Icon Catalog link"
            replaces self
            prereq ( brim_abiword.sw.eoe 1 maxint )
            exp brim_abiword.sw.desktop
        endsubsys
        subsys hdr
            id "headers and pkg-config file (to build against libabiword)"
            replaces self
            prereq (
                brim_abiword.sw.eoe 1 maxint
                brim_gtk3.sw.hdr 2026122418 maxint
                brim_glib.sw.hdr 2026122407 maxint
                brim_pango.sw.hdr 2026122820 maxint
                brim_cairo.sw.hdr 2026122403 maxint
                brim_librsvg.sw.hdr 2026122911 maxint
                brim_goffice.sw.hdr 2026123103 maxint
                brim_libgsf.sw.hdr 2026123012 maxint
                brim_libxslt.sw.hdr 2026123009 maxint
                brim_wv.sw.hdr 2026123015 maxint
                brim_enchant.sw.hdr 2026123016 maxint
                brim_fribidi.sw.hdr 2026122402 maxint
                brim_x11pc.sw.hdr 2026122322 maxint
            )
            exp brim_abiword.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_abiword.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_abiword.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_abiword.opt.patches
        endsubsys
        subsys src
            id "original source code, abitest.sh, mkfti.pl and abiword.ftr"
            replaces self
            exp brim_abiword.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_abiword.opt.dist
        endsubsys
    endimage
endproduct
