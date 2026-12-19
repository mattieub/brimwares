# tardist 6.6-2
product brim_ncurses
    id "ncurses 6.6 Terminal Handling Library (wide character)"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared libraries"
            replaces self
            prereq ( brim_ncurses.sw.terminfo 1 maxint )
            exp brim_ncurses.sw.lib
        endsubsys
        subsys terminfo default
            id "terminfo database"
            replaces self
            exp brim_ncurses.sw.terminfo
        endsubsys
        subsys eoe default
            id "terminfo tools and terminal commands"
            replaces self
            prereq ( brim_ncurses.sw.lib 1 maxint )
            exp brim_ncurses.sw.eoe
        endsubsys
        subsys hdr default
            id "headers and static libraries"
            replaces self
            prereq ( brim_ncurses.sw.lib 1 maxint )
            exp brim_ncurses.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_ncurses.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_ncurses.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_ncurses.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_ncurses.opt.dist
        endsubsys
    endimage
endproduct
