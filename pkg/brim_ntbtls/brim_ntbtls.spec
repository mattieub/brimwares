# tardist 0.3.2-1
product brim_ntbtls
    id "ntbTLS 0.3.2 TLS library of GnuPG"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            prereq (
                brim_libgpg_error.sw.lib 2026122923 maxint
                brim_libgcrypt.sw.lib 2026123001 maxint
                brim_libksba.sw.lib 2026122922 maxint
            )
            exp brim_ntbtls.sw.lib
        endsubsys
        subsys hdr default
            id "header, ntbtls-config, pkg-config and m4 macros"
            replaces self
            prereq (
                brim_ntbtls.sw.lib 1 maxint
                brim_libgpg_error.sw.hdr 2026122923 maxint
                brim_libgcrypt.sw.hdr 2026123001 maxint
                brim_libksba.sw.hdr 2026122922 maxint
            )
            exp brim_ntbtls.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_ntbtls.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_ntbtls.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_ntbtls.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_ntbtls.opt.dist
        endsubsys
    endimage
endproduct
