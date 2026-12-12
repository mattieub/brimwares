# tardist 1.0.8-1
product brim_bzip2
    id "bzip2 1.0.8 Compression Utility and Library"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "bzip2 commands"
            replaces self
            exp brim_bzip2.sw.eoe
        endsubsys
        subsys lib default
            id "shared library"
            replaces self
            exp brim_bzip2.sw.lib
        endsubsys
        subsys hdr default
            id "header file and static library"
            replaces self
            prereq ( brim_bzip2.sw.lib 1 maxint )
            exp brim_bzip2.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_bzip2.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_bzip2.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_bzip2.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_bzip2.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_bzip2.opt.dist
        endsubsys
    endimage
endproduct
