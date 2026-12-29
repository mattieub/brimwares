# tardist 4.6.2-1
product brim_audacious
    id "Audacious 4.6.2 music player (GTK 3)"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared libraries (libaudcore, libaudgui, libaudtag)"
            replaces self
            prereq (
                brim_glib.sw.lib 2026122407 maxint
                brim_gettext.sw.lib 2026122314 maxint
                brim_libiconv.sw.lib 2026121423 maxint
                brim_gtk3.sw.lib 2026122418 maxint
                brim_pango.sw.lib 2026122820 maxint
                brim_harfbuzz.sw.lib 2026122820 maxint
                brim_cairo.sw.lib 2026122403 maxint
                brim_atk.sw.lib 2026122402 maxint
                brim_gdk_pixbuf.sw.lib 2026122402 maxint
            )
            exp brim_audacious.sw.lib
        endsubsys
        subsys eoe default
            id "audacious, its icons and translations"
            replaces self
            prereq (
                brim_audacious.sw.lib 1 maxint
                brim_hicolor_icon_theme.sw.eoe 2026122411 maxint
            )
            exp brim_audacious.sw.eoe
        endsubsys
        subsys hdr default
            id "headers and pkg-config file (to build plugins)"
            replaces self
            prereq (
                brim_audacious.sw.lib 1 maxint
                brim_glib.sw.hdr 2026122407 maxint
                brim_gtk3.sw.hdr 2026122418 maxint
            )
            exp brim_audacious.sw.hdr
        endsubsys
        subsys desktop default
            id "desktop icon and Icon Catalog links"
            replaces self
            prereq ( brim_audacious.sw.eoe 1 maxint )
            exp brim_audacious.sw.desktop
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_audacious.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_audacious.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_audacious.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_audacious.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_audacious.opt.dist
        endsubsys
    endimage
endproduct
