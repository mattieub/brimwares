# tardist 5.45.4-3
product brim_expect
    id "Expect 5.45.4 automation of interactive programs"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "expect, its example scripts and the Expect package"
            replaces self
            prereq (
                brim_tcl.sw.lib 1 maxint
                brim_tcl.sw.eoe 1 maxint
            )
            exp brim_expect.sw.eoe
        endsubsys
        subsys hdr default
            id "headers of the C library"
            replaces self
            prereq ( brim_expect.sw.eoe 1 maxint )
            exp brim_expect.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_expect.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_expect.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_expect.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_expect.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_expect.opt.dist
        endsubsys
    endimage
endproduct
