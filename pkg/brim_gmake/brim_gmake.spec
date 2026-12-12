# tardist 4.4.1-1
product brim_gmake
    id "GNU make 4.4.1"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "gmake command"
            replaces self
            exp brim_gmake.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_gmake.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_gmake.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_gmake.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_gmake.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_gmake.opt.dist
        endsubsys
    endimage
endproduct
