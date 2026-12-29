# tardist 1.9.2-1
product brim_libksba
    id "libksba 1.9.2 X.509 and CMS library of GnuPG"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            prereq (
                brim_libgpg_error.sw.lib 2026122922 maxint
            )
            exp brim_libksba.sw.lib
        endsubsys
        subsys hdr default
            id "header, ksba-config, pkg-config and m4 macros"
            replaces self
            prereq (
                brim_libksba.sw.lib 1 maxint
                brim_libgpg_error.sw.hdr 2026122922 maxint
            )
            exp brim_libksba.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libksba.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_libksba.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_libksba.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libksba.opt.dist
        endsubsys
    endimage
endproduct
