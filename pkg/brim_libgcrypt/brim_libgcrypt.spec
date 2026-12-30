# tardist 1.12.5-1
product brim_libgcrypt
    id "libgcrypt 1.12.5 cryptographic library of GnuPG"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library, dumpsexp, hmac256 and mpicalc"
            replaces self
            prereq (
                brim_libgpg_error.sw.lib 2026122923 maxint
            )
            exp brim_libgcrypt.sw.lib
        endsubsys
        subsys hdr default
            id "header, libgcrypt-config, pkg-config and m4 macros"
            replaces self
            prereq (
                brim_libgcrypt.sw.lib 1 maxint
                brim_libgpg_error.sw.hdr 2026122923 maxint
            )
            exp brim_libgcrypt.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libgcrypt.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_libgcrypt.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_libgcrypt.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libgcrypt.opt.dist
        endsubsys
    endimage
endproduct
