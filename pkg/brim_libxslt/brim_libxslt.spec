# tardist 1.1.45-1
product brim_libxslt
    id "libxslt 1.1.45 XSLT library and xsltproc"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared libraries libxslt and libexslt"
            replaces self
            prereq ( brim_libxml2.sw.lib 2026122322 maxint )
            exp brim_libxslt.sw.lib
        endsubsys
        subsys eoe default
            id "xsltproc"
            replaces self
            prereq ( brim_libxslt.sw.lib 1 maxint )
            exp brim_libxslt.sw.eoe
        endsubsys
        subsys hdr default
            id "headers, xslt-config, pkg-config and CMake files"
            replaces self
            prereq (
                brim_libxslt.sw.lib 1 maxint
                brim_libxml2.sw.hdr 2026122322 maxint
            )
            exp brim_libxslt.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_libxslt.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libxslt.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_libxslt.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_libxslt.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libxslt.opt.dist
        endsubsys
    endimage
endproduct
