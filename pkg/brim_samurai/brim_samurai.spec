# tardist 1.3-1
product brim_samurai
    id "samurai 1.3 build tool (ninja)"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "samu, and ninja as a link to it"
            replaces self
            exp brim_samurai.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_samurai.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_samurai.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_samurai.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_samurai.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_samurai.opt.dist
        endsubsys
    endimage
endproduct
