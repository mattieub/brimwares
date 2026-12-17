# tardist 3.3-1
product brim_gperf
    id "GNU gperf 3.3 perfect hash function generator"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "gperf command"
            replaces self
            exp brim_gperf.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_gperf.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_gperf.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_gperf.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_gperf.opt.dist
        endsubsys
    endimage
endproduct
