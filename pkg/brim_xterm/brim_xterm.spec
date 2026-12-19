# tardist 414-4
product brim_xterm
    id "xterm 414 terminal emulator for X"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "xterm, uxterm and resize"
            replaces self
            prereq (
                brim_ncurses.sw.lib 2026121921 maxint
                brim_ncurses.sw.terminfo 1 maxint
                brim_libxft.sw.lib 2026121921 maxint
            )
            exp brim_xterm.sw.eoe
        endsubsys
        subsys desktop default
            id "desktop icon and Icon Catalog link"
            replaces self
            prereq ( brim_xterm.sw.eoe 1 maxint )
            exp brim_xterm.sw.desktop
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_xterm.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_xterm.opt.relnotes
        endsubsys
        subsys patches
            id "MIPSpro and IRIX patches"
            replaces self
            exp brim_xterm.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_xterm.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_xterm.opt.dist
        endsubsys
    endimage
endproduct
