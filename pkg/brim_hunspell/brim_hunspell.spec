# tardist 1.7.6-1
product brim_hunspell
    id "Hunspell 1.7.6 spelling library and checker"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library libhunspell-1.7"
            replaces self
            exp brim_hunspell.sw.lib
        endsubsys
        subsys eoe default
            id "hunspell, its tools and translations"
            replaces self
            prereq (
                brim_hunspell.sw.lib 1 maxint
                brim_ncurses.sw.lib 2026121921 maxint
                brim_readline.sw.lib 2026121922 maxint
                brim_gettext.sw.lib 2026122314 maxint
                brim_libiconv.sw.lib 2026121423 maxint
            )
            exp brim_hunspell.sw.eoe
        endsubsys
        subsys hdr default
            id "headers and pkg-config file"
            replaces self
            prereq ( brim_hunspell.sw.lib 1 maxint )
            exp brim_hunspell.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_hunspell.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_hunspell.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_hunspell.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_hunspell.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_hunspell.opt.dist
        endsubsys
    endimage
endproduct
