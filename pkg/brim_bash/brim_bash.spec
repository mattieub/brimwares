# tardist 5.3.20-2
product brim_bash
    id "GNU bash 5.3.20 shell"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "bash shell"
            replaces self
            exp brim_bash.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_bash.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_bash.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_bash.opt.patches
        endsubsys
        subsys src
            id "original source code and official patches"
            replaces self
            exp brim_bash.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_bash.opt.dist
        endsubsys
    endimage
endproduct
