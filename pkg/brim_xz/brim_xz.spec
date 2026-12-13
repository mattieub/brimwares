# tardist 5.8.5-1
product brim_xz
    id "XZ Utils 5.8.5 Data Compression"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            exp brim_xz.sw.lib
        endsubsys
        subsys eoe default
            id "xz, xzdec, lzmainfo and scripts"
            replaces self
            prereq ( brim_xz.sw.lib 1 maxint )
            exp brim_xz.sw.eoe
        endsubsys
        subsys hdr default
            id "headers and static library"
            replaces self
            prereq ( brim_xz.sw.lib 1 maxint )
            exp brim_xz.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_xz.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_xz.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_xz.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_xz.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_xz.opt.dist
        endsubsys
    endimage
endproduct
