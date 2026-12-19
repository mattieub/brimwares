# tardist 5.4.2-1
product brim_gawk
    id "gawk 5.4.2 GNU awk"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "gawk (also awk), gawkbug, extensions, awk library"
            replaces self
            exp brim_gawk.sw.eoe
        endsubsys
        subsys hdr
            id "gawkapi.h, to write extensions"
            replaces self
            prereq ( brim_gawk.sw.eoe 1 maxint )
            exp brim_gawk.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages and manuals"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_gawk.man.manpages
        endsubsys
        subsys info
            id "gawk manuals (GNU info)"
            replaces self
            exp brim_gawk.man.info
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_gawk.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_gawk.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_gawk.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_gawk.opt.dist
        endsubsys
    endimage
endproduct
