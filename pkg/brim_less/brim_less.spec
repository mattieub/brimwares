# tardist 710-1
product brim_less
    id "less 710 pager"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "less and lessecho"
            replaces self
            prereq (
                brim_ncurses.sw.lib 1 maxint
                brim_ncurses.sw.terminfo 1 maxint
                brim_pcre2.sw.lib 1 maxint
            )
            exp brim_less.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_less.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_less.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch (test suite)"
            replaces self
            exp brim_less.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_less.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_less.opt.dist
        endsubsys
    endimage
endproduct
