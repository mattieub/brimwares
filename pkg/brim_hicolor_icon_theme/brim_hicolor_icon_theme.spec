# tardist 0.18-1
product brim_hicolor_icon_theme
    id "hicolor-icon-theme 0.18 fallback icon theme"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "the hicolor icon theme (index.theme)"
            replaces self
            exp brim_hicolor_icon_theme.sw.eoe
        endsubsys
        subsys hdr default
            id "pkg-config file (default-icon-theme.pc)"
            replaces self
            prereq ( brim_hicolor_icon_theme.sw.eoe 1 maxint )
            exp brim_hicolor_icon_theme.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_hicolor_icon_theme.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_hicolor_icon_theme.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_hicolor_icon_theme.opt.dist
        endsubsys
    endimage
endproduct
