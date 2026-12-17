# tardist 10-1
product brim_libjpeg
    id "IJG JPEG library v10"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            exp brim_libjpeg.sw.lib
        endsubsys
        subsys eoe default
            id "cjpeg, djpeg, jpegtran, rdjpgcom, wrjpgcom"
            replaces self
            prereq ( brim_libjpeg.sw.lib 1 maxint )
            exp brim_libjpeg.sw.eoe
        endsubsys
        subsys hdr default
            id "headers, static library and pkg-config"
            replaces self
            prereq ( brim_libjpeg.sw.lib 1 maxint )
            exp brim_libjpeg.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_libjpeg.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libjpeg.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_libjpeg.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libjpeg.opt.dist
        endsubsys
    endimage
endproduct
