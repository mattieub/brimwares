# tardist 3.38.0-1
product brim_adwaita_icon_theme
    id "adwaita-icon-theme 3.38.0 icon theme of GNOME"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "the Adwaita icon theme"
            replaces self
            prereq (
                brim_hicolor_icon_theme.sw.eoe 2026122411 maxint
                brim_gtk3.sw.eoe 2026122411 maxint
            )
            exp brim_adwaita_icon_theme.sw.eoe
        endsubsys
        subsys hdr default
            id "pkg-config file (adwaita-icon-theme.pc)"
            replaces self
            prereq ( brim_adwaita_icon_theme.sw.eoe 1 maxint )
            exp brim_adwaita_icon_theme.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_adwaita_icon_theme.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_adwaita_icon_theme.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_adwaita_icon_theme.opt.dist
        endsubsys
    endimage
endproduct
