# tardist 1.62-1
product brim_libgpg_error
    id "libgpg-error 1.62 error codes and runtime of GnuPG"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library, translations and gpg-error"
            replaces self
            prereq (
                brim_gettext.sw.lib 2026122314 maxint
            )
            exp brim_libgpg_error.sw.lib
        endsubsys
        subsys hdr default
            id "headers, pkg-config, gpgrt-config, yat2m and m4 macros"
            replaces self
            prereq (
                brim_libgpg_error.sw.lib 1 maxint
                brim_bash.sw.eoe 2026121307 maxint
            )
            exp brim_libgpg_error.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_libgpg_error.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libgpg_error.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_libgpg_error.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_libgpg_error.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libgpg_error.opt.dist
        endsubsys
    endimage
endproduct
