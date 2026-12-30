# tardist 2.6.2-1
product brim_libtool
    id "GNU Libtool 2.6.2"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "libtool, libtoolize, libtool-next-version and the macros"
            replaces self
            prereq (
                brim_bash.sw.eoe 2026121307 maxint
                brim_sed.sw.eoe 1 maxint
            )
            exp brim_libtool.sw.eoe
        endsubsys
        subsys lib default
            id "libltdl, the dlopen wrapper library"
            replaces self
            exp brim_libtool.sw.lib
        endsubsys
        subsys hdr default
            id "headers of libltdl"
            replaces self
            prereq ( brim_libtool.sw.lib 1 maxint )
            exp brim_libtool.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_libtool.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libtool.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_libtool.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_libtool.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libtool.opt.dist
        endsubsys
    endimage
endproduct
