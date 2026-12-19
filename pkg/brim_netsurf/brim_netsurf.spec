# tardist 3.11-2
product brim_netsurf
    id "NetSurf 3.11 web browser (framebuffer frontend, SDL)"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "NetSurf web browser (netsurf-fb)"
            replaces self
            prereq (
                brim_curl.sw.lib 2026121614 maxint
                brim_expat.sw.lib 2026121622 maxint
                brim_libiconv.sw.lib 2026121423 maxint
                brim_libjpeg.sw.lib 2026121702 maxint
                brim_libpng.sw.lib 2026121702 maxint
                brim_libressl.sw.lib 2026121611 maxint
                brim_sdl12compat.sw.lib 2026121819 maxint
                brim_sdl2.sw.lib 2026121820 maxint
                brim_zlib.sw.lib 2026121610 maxint
            )
            exp brim_netsurf.sw.eoe
        endsubsys
        subsys desktop default
            id "desktop icon and Icon Catalog link"
            replaces self
            prereq ( brim_netsurf.sw.eoe 1 maxint )
            exp brim_netsurf.sw.desktop
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_netsurf.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_netsurf.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_netsurf.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_netsurf.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_netsurf.opt.dist
        endsubsys
    endimage
endproduct
