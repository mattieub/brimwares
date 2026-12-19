# tardist 8.3.6-1
product brim_readline
    id "GNU readline 8.3 (patch level 6) line editing library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared libraries"
            replaces self
            prereq ( brim_ncurses.sw.lib 2026121921 maxint )
            exp brim_readline.sw.lib
        endsubsys
        subsys hdr default
            id "headers, static libraries and pkg-config"
            replaces self
            prereq (
                brim_readline.sw.lib 1 maxint
                brim_ncurses.sw.hdr 2026121921 maxint
            )
            exp brim_readline.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages and info"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_readline.man.manpages
        endsubsys
        subsys info
            id "info manuals"
            replaces self
            exp brim_readline.man.info
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_readline.opt.relnotes
        endsubsys
        subsys patches
            id "official patches of GNU and IRIX patch"
            replaces self
            exp brim_readline.opt.patches
        endsubsys
        subsys src
            id "original source code and test script"
            replaces self
            exp brim_readline.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_readline.opt.dist
        endsubsys
    endimage
endproduct
