# tardist 3.5.2-2
product brim_rsync
    id "rsync 3.5.2 file synchronization"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "rsync"
            replaces self
            exp brim_rsync.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_rsync.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_rsync.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_rsync.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_rsync.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_rsync.opt.dist
        endsubsys
    endimage
endproduct
