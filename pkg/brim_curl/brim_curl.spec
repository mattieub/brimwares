# tardist 8.24.0-2
product brim_curl
    id "curl 8.24.0 URL transfer tool and library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "libcurl shared library"
            replaces self
            prereq (
                brim_libressl.sw.lib 2026121611 maxint
                brim_zlib.sw.lib 1 maxint
            )
            exp brim_curl.sw.lib
        endsubsys
        subsys eoe default
            id "curl command"
            replaces self
            prereq ( brim_curl.sw.lib 1 maxint )
            exp brim_curl.sw.eoe
        endsubsys
        subsys hdr default
            id "header files and curl-config"
            replaces self
            prereq ( brim_curl.sw.lib 1 maxint )
            exp brim_curl.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_curl.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_curl.opt.relnotes
        endsubsys
        subsys patches
            id "MIPSpro and IRIX patches"
            replaces self
            exp brim_curl.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_curl.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_curl.opt.dist
        endsubsys
    endimage
endproduct
