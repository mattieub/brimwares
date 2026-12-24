# tardist 1.0.9-1
product brim_gnome_mplayer
    id "GNOME MPlayer 1.0.9 media player (GTK 3)"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "gnome-mplayer, its icons and translations"
            replaces self
            prereq (
                brim_gmtk.sw.lib 2026122419 maxint
                brim_mplayer.sw.eoe 2026122308 maxint
                brim_gtk3.sw.lib 2026122418 maxint
                brim_glib.sw.lib 2026122407 maxint
                brim_gettext.sw.lib 2026122314 maxint
                brim_cairo.sw.lib 2026122403 maxint
                brim_pango.sw.lib 2026122404 maxint
                brim_harfbuzz.sw.lib 2026122404 maxint
                brim_atk.sw.lib 2026122402 maxint
                brim_gdk_pixbuf.sw.lib 2026122402 maxint
                brim_hicolor_icon_theme.sw.eoe 2026122411 maxint
            )
            exp brim_gnome_mplayer.sw.eoe
        endsubsys
        subsys desktop default
            id "desktop icon and Icon Catalog links"
            replaces self
            prereq ( brim_gnome_mplayer.sw.eoe 1 maxint )
            exp brim_gnome_mplayer.sw.desktop
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_gnome_mplayer.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_gnome_mplayer.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch and the patches of Arch Linux"
            replaces self
            exp brim_gnome_mplayer.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_gnome_mplayer.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_gnome_mplayer.opt.dist
        endsubsys
    endimage
endproduct
