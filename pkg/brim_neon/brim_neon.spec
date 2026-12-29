# tardist 0.37.1-1
product brim_neon
    id "neon 0.37.1 HTTP and WebDAV client library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            prereq (
                brim_libressl.sw.lib 2026121611 maxint
                brim_expat.sw.lib 2026122117 maxint
                brim_zlib.sw.lib 2026121610 maxint
                brim_gettext.sw.lib 2026122314 maxint
            )
            exp brim_neon.sw.lib
        endsubsys
        subsys hdr default
            id "headers, static library, pkg-config and neon-config"
            replaces self
            prereq ( brim_neon.sw.lib 1 maxint )
            exp brim_neon.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_neon.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_neon.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_neon.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_neon.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_neon.opt.dist
        endsubsys
    endimage
endproduct
