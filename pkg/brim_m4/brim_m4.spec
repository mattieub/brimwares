# tardist 1.4.21-1
product brim_m4
    id "GNU m4 1.4.21"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "GNU m4 (m4, gm4)"
            replaces self
            exp brim_m4.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_m4.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_m4.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX and MIPSpro patch"
            replaces self
            exp brim_m4.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_m4.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_m4.opt.dist
        endsubsys
    endimage
endproduct
