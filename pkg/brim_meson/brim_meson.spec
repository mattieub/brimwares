# tardist 1.13.0-1
product brim_meson
    id "Meson 1.13.0 build system"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "meson (Python), zsh completion"
            replaces self
            prereq (
                brim_python3.sw.base 1 maxint
                brim_samurai.sw.eoe 1 maxint
            )
            exp brim_meson.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_meson.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_meson.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_meson.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_meson.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_meson.opt.dist
        endsubsys
    endimage
endproduct
