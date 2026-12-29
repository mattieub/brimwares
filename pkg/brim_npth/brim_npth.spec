# tardist 1.8-1
product brim_npth
    id "nPth 1.8 threads of GnuPG"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            exp brim_npth.sw.lib
        endsubsys
        subsys hdr default
            id "header, pkg-config and m4 macros"
            replaces self
            prereq ( brim_npth.sw.lib 1 maxint )
            exp brim_npth.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_npth.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_npth.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_npth.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_npth.opt.dist
        endsubsys
    endimage
endproduct
