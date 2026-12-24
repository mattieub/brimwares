# tardist 2.62.2-1
product brim_atk
    id "ATK 2.62.2 accessibility toolkit (from at-spi2-core)"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library and its messages"
            replaces self
            prereq (
                brim_glib.sw.lib 2026122321 maxint
                brim_gettext.sw.lib 2026122314 maxint
            )
            exp brim_atk.sw.lib
        endsubsys
        subsys hdr default
            id "headers, static library and pkg-config file"
            replaces self
            prereq (
                brim_atk.sw.lib 1 maxint
                brim_glib.sw.hdr 2026122321 maxint
            )
            exp brim_atk.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_atk.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_atk.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_atk.opt.dist
        endsubsys
    endimage
endproduct
