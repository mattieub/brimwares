# tardist 3.8-1
product brim_tmux
    id "tmux 3.8 Terminal Multiplexer"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "tmux"
            replaces self
            prereq (
                brim_ncurses.sw.lib 1 maxint
                brim_ncurses.sw.terminfo 1 maxint
                brim_libevent.sw.lib 1 maxint
                brim_utf8proc.sw.lib 1 maxint
            )
            exp brim_tmux.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_tmux.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_tmux.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_tmux.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_tmux.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_tmux.opt.dist
        endsubsys
    endimage
endproduct
