# tardist 1.14.6-1
product brim_mandoc
    id "mandoc 1.14.6 man page formatter"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "mandoc, demandoc, soelim, man, apropos, whatis, makewhatis, mandoc-manfmt"
            replaces self
            prereq ( brim_zlib.sw.lib 2026121610 maxint )
            exp brim_mandoc.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_mandoc.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_mandoc.opt.relnotes
        endsubsys
        subsys src
            id "original source code and patch"
            replaces self
            exp brim_mandoc.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_mandoc.opt.dist
        endsubsys
    endimage
endproduct
