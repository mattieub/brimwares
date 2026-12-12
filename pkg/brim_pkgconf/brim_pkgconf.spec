# tardist 2.5.1-1
product brim_pkgconf
    id "pkgconf 2.5.1 Package Compiler and Linker Metadata Toolkit"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "pkgconf, pkg-config and pkg.m4"
            replaces self
            exp brim_pkgconf.sw.eoe
        endsubsys
        subsys hdr default
            id "libpkgconf static library and headers"
            replaces self
            exp brim_pkgconf.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_pkgconf.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_pkgconf.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_pkgconf.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_pkgconf.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_pkgconf.opt.dist
        endsubsys
    endimage
endproduct
