# tardist 1.6.3-2
product brim_dejagnu
    id "DejaGnu 1.6.3 testing framework"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "runtest, the dejagnu launcher and the framework"
            replaces self
            prereq (
                brim_expect.sw.eoe 1 maxint
                brim_tcl.sw.eoe 1 maxint
            )
            exp brim_dejagnu.sw.eoe
        endsubsys
        subsys hdr default
            id "dejagnu.h, for test programs in C and C++"
            replaces self
            exp brim_dejagnu.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_dejagnu.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_dejagnu.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_dejagnu.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_dejagnu.opt.dist
        endsubsys
    endimage
endproduct
