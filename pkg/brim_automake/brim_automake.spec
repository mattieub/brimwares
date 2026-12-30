# tardist 1.20-1
product brim_automake
    id "GNU Automake 1.20"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "automake, aclocal"
            replaces self
            prereq (
                brim_perl.sw.eoe 2026121404 maxint
                brim_autoconf.sw.eoe 2026122913 maxint
            )
            exp brim_automake.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_automake.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_automake.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_automake.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_automake.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_automake.opt.dist
        endsubsys
    endimage
endproduct
