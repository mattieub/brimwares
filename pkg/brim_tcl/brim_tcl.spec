# tardist 8.6.18-1
product brim_tcl
    id "Tcl 8.6.18 Tool Command Language"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library and script library"
            replaces self
            prereq ( brim_zlib.sw.lib 1 maxint )
            exp brim_tcl.sw.lib
        endsubsys
        subsys eoe default
            id "tclsh"
            replaces self
            prereq ( brim_tcl.sw.lib 1 maxint )
            exp brim_tcl.sw.eoe
        endsubsys
        subsys hdr default
            id "headers, stub library, tclConfig.sh"
            replaces self
            prereq ( brim_tcl.sw.lib 1 maxint )
            exp brim_tcl.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_tcl.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_tcl.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_tcl.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_tcl.opt.dist
        endsubsys
    endimage
endproduct
