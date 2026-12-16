# tardist 2.11.0-1
product brim_expat
    id "Expat 2.11.0 XML parser library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            exp brim_expat.sw.lib
        endsubsys
        subsys eoe default
            id "xmlwf (XML well-formedness checker)"
            replaces self
            prereq ( brim_expat.sw.lib 1 maxint )
            exp brim_expat.sw.eoe
        endsubsys
        subsys hdr default
            id "headers, static library, pkg-config and CMake files"
            replaces self
            prereq ( brim_expat.sw.lib 1 maxint )
            exp brim_expat.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_expat.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_expat.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_expat.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_expat.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_expat.opt.dist
        endsubsys
    endimage
endproduct
