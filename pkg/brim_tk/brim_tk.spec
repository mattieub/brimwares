# tardist 8.6.18-1
product brim_tk
    id "Tk 8.6.18 Graphical User Interface Toolkit"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library and script library"
            replaces self
            prereq (
                brim_tcl.sw.lib 2026121923 maxint
                brim_libxft.sw.lib 2026121921 maxint
                brim_fontconfig.sw.lib 2026121920 maxint
                brim_freetype.sw.lib 2026121920 maxint
                brim_zlib.sw.lib 1 maxint
            )
            exp brim_tk.sw.lib
        endsubsys
        subsys eoe default
            id "wish"
            replaces self
            prereq ( brim_tk.sw.lib 1 maxint )
            exp brim_tk.sw.eoe
        endsubsys
        subsys hdr default
            id "headers, stub library, tkConfig.sh"
            replaces self
            prereq (
                brim_tk.sw.lib 1 maxint
                brim_tcl.sw.hdr 2026121923 maxint
            )
            exp brim_tk.sw.hdr
        endsubsys
        subsys demos
            id "widget demonstrations"
            replaces self
            prereq ( brim_tk.sw.eoe 1 maxint )
            exp brim_tk.sw.demos
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_tk.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_tk.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_tk.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_tk.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_tk.opt.dist
        endsubsys
    endimage
endproduct
