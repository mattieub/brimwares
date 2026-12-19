# tardist 9.2.1421-1
product brim_vim
    id "vim 9.2.1421 Vi IMproved text editor"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "vim, its runtime files and xxd"
            replaces self
            prereq (
                brim_ncurses.sw.lib 1 maxint
                brim_ncurses.sw.terminfo 1 maxint
                brim_libiconv.sw.lib 1 maxint
            )
            exp brim_vim.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_vim.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_vim.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_vim.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_vim.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_vim.opt.dist
        endsubsys
    endimage
endproduct
