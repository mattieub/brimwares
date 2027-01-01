# tardist 8.0-1
product brim_pf
    id "PF 8.0, the packet filter of OpenBSD"
    image sw
        id "software"
        version 1
        order 9999
        subsys base default
            id "PF kernel module, pfctl, start script (off: see the release notes)"
            replaces self
            exp brim_pf.sw.base
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_pf.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_pf.opt.relnotes
        endsubsys
        subsys src
            id "source code (pf-irix: OpenBSD 8.0 files and the IRIX layer)"
            replaces self
            exp brim_pf.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_pf.opt.dist
        endsubsys
    endimage
endproduct
