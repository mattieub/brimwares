# tardist 1.19.1-2
product brim_libiconv
    id "GNU libiconv 1.19.1 Character Set Conversion"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared libraries"
            replaces self
            exp brim_libiconv.sw.lib
        endsubsys
        subsys eoe default
            id "iconv command (iconv, giconv)"
            replaces self
            prereq ( brim_libiconv.sw.lib 1 maxint )
            exp brim_libiconv.sw.eoe
        endsubsys
        subsys hdr default
            id "headers and static libraries"
            replaces self
            prereq ( brim_libiconv.sw.lib 1 maxint )
            exp brim_libiconv.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_libiconv.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libiconv.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_libiconv.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_libiconv.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libiconv.opt.dist
        endsubsys
    endimage
endproduct
