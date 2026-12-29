# tardist 3.0.2-1
product brim_libassuan
    id "libassuan 3.0.2 IPC library of GnuPG"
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
            exp brim_libassuan.sw.lib
        endsubsys
        subsys hdr default
            id "header, libassuan-config, pkg-config and m4 macros"
            replaces self
            prereq (
                brim_libassuan.sw.lib 1 maxint
                brim_libgpg_error.sw.hdr 2026122922 maxint
            )
            exp brim_libassuan.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libassuan.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_libassuan.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_libassuan.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libassuan.opt.dist
        endsubsys
    endimage
endproduct
