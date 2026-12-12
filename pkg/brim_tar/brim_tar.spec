# tardist 1.35-1
product brim_tar
    id "GNU tar 1.35"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "GNU tar (tar, gtar)"
            replaces self
            exp brim_tar.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_tar.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_tar.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_tar.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_tar.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_tar.opt.dist
        endsubsys
    endimage
endproduct
