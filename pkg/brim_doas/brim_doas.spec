# tardist 6.8.2-2
product brim_doas
    id "OpenDoas 6.8.2 Run Commands as Another User"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "doas (setuid root; needs /etc/doas.conf and /etc/shadow)"
            replaces self
            exp brim_doas.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_doas.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_doas.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_doas.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_doas.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_doas.opt.dist
        endsubsys
    endimage
endproduct
