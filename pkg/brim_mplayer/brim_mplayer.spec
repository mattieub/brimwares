# tardist 1.5-1
product brim_mplayer
    id "MPlayer 1.5 movie player (with FFmpeg)"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "MPlayer and MEncoder"
            replaces self
            prereq (
                brim_bzip2.sw.lib 1 maxint
                brim_fontconfig.sw.lib 2026121920 maxint
                brim_freetype.sw.lib 2026121920 maxint
                brim_libiconv.sw.lib 2026121423 maxint
                brim_libjpeg.sw.lib 2026121702 maxint
                brim_libpng.sw.lib 2026121702 maxint
                brim_zlib.sw.lib 2026121610 maxint
            )
            exp brim_mplayer.sw.eoe
        endsubsys
        subsys desktop default
            id "desktop icon and Icon Catalog links"
            replaces self
            prereq ( brim_mplayer.sw.eoe 1 maxint )
            exp brim_mplayer.sw.desktop
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_mplayer.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_mplayer.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_mplayer.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_mplayer.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_mplayer.opt.dist
        endsubsys
    endimage
endproduct
