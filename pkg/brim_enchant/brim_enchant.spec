# tardist 2.8.22-1
product brim_enchant
    id "Enchant 2.8.22 spelling library, with its Hunspell provider"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library libenchant-2 and the Hunspell provider"
            replaces self
            prereq (
                brim_glib.sw.lib 2026122407 maxint
                brim_gettext.sw.lib 2026122314 maxint
                brim_hunspell.sw.lib 2026123014 maxint
            )
            exp brim_enchant.sw.lib
        endsubsys
        subsys eoe default
            id "enchant-2 and enchant-lsmod-2"
            replaces self
            prereq ( brim_enchant.sw.lib 1 maxint )
            exp brim_enchant.sw.eoe
        endsubsys
        subsys hdr default
            id "headers and pkg-config file"
            replaces self
            prereq (
                brim_enchant.sw.lib 1 maxint
                brim_glib.sw.hdr 2026122407 maxint
            )
            exp brim_enchant.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages, and their HTML versions"
            replaces self
            exp brim_enchant.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_enchant.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_enchant.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_enchant.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_enchant.opt.dist
        endsubsys
    endimage
endproduct
