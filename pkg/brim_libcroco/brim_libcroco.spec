# tardist 0.6.13-1
product brim_libcroco
    id "libcroco 0.6.13 CSS2 parsing and selection library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            prereq (
                brim_glib.sw.lib 2026122407 maxint
                brim_libxml2.sw.lib 2026122322 maxint
            )
            exp brim_libcroco.sw.lib
        endsubsys
        subsys eoe default
            id "csslint-0.6"
            replaces self
            prereq ( brim_libcroco.sw.lib 1 maxint )
            exp brim_libcroco.sw.eoe
        endsubsys
        subsys hdr default
            id "headers, static library, croco-0.6-config, pkg-config file"
            replaces self
            prereq (
                brim_libcroco.sw.lib 1 maxint
                brim_glib.sw.hdr 2026122407 maxint
                brim_libxml2.sw.hdr 2026122322 maxint
            )
            exp brim_libcroco.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libcroco.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_libcroco.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libcroco.opt.dist
        endsubsys
    endimage
endproduct
