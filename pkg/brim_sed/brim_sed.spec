# tardist 4.10-1
product brim_sed
    id "GNU sed 4.10"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "GNU sed (sed, gsed)"
            replaces self
            exp brim_sed.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_sed.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_sed.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_sed.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_sed.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_sed.opt.dist
        endsubsys
    endimage
endproduct
