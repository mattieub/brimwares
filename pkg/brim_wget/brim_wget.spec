# tardist 1.25.0-1
product brim_wget
    id "wget 1.25.0 GNU network downloader"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "wget command"
            replaces self
            prereq (
                brim_libressl.sw.lib 2026121611 maxint
                brim_zlib.sw.lib 1 maxint
                brim_pcre2.sw.lib 1 maxint
                brim_libiconv.sw.lib 1 maxint
            )
            exp brim_wget.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_wget.man.manpages
        endsubsys
        subsys info
            id "wget manual (GNU info)"
            replaces self
            exp brim_wget.man.info
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_wget.opt.relnotes
        endsubsys
        subsys patches
            id "MIPSpro and IRIX patches"
            replaces self
            exp brim_wget.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_wget.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_wget.opt.dist
        endsubsys
    endimage
endproduct
