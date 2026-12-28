# tardist 1.34.1-1
product brim_mpg123
    id "mpg123 1.34.1 MPEG audio decoder and player"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared libraries libmpg123, libout123 and libsyn123"
            replaces self
            exp brim_mpg123.sw.lib
        endsubsys
        subsys eoe default
            id "mpg123, out123, mpg123-id3dump and mpg123-strip"
            replaces self
            prereq ( brim_mpg123.sw.lib 1 maxint )
            exp brim_mpg123.sw.eoe
        endsubsys
        subsys hdr default
            id "headers, static libraries and pkg-config"
            replaces self
            prereq ( brim_mpg123.sw.lib 1 maxint )
            exp brim_mpg123.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_mpg123.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_mpg123.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_mpg123.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_mpg123.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_mpg123.opt.dist
        endsubsys
    endimage
endproduct
