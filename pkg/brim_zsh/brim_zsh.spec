# tardist 5.9.2-2
product brim_zsh
    id "zsh 5.9.2 Z Shell"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "zsh and its functions"
            replaces self
            prereq (
                brim_ncurses.sw.lib 1 maxint
                brim_ncurses.sw.terminfo 1 maxint
                brim_pcre2.sw.lib 1 maxint
                brim_libiconv.sw.lib 1 maxint
            )
            exp brim_zsh.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_zsh.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_zsh.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_zsh.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_zsh.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_zsh.opt.dist
        endsubsys
    endimage
endproduct
