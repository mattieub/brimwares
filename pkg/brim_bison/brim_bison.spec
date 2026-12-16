# tardist 3.8.2-1
product brim_bison
    id "GNU bison 3.8.2"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "GNU bison (bison and its skeletons)"
            replaces self
            prereq (
                brim_m4.sw.eoe 2026121615 maxint
                brim_libiconv.sw.lib 2026121423 maxint
            )
            exp brim_bison.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_bison.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_bison.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_bison.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_bison.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_bison.opt.dist
        endsubsys
    endimage
endproduct
