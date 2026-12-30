# tardist 2026.12.26-1
product brim_autoconf_archive
    id "GNU Autoconf Archive 2026.12.26"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "m4 macros for configure.ac (AX_*)"
            replaces self
            exp brim_autoconf_archive.sw.eoe
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_autoconf_archive.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_autoconf_archive.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_autoconf_archive.opt.dist
        endsubsys
    endimage
endproduct
