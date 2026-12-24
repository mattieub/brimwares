# tardist 1.0.18-1
product brim_fribidi
    id "GNU FriBidi 1.0.18 Unicode bidirectional algorithm library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            exp brim_fribidi.sw.lib
        endsubsys
        subsys eoe default
            id "fribidi command"
            replaces self
            prereq ( brim_fribidi.sw.lib 1 maxint )
            exp brim_fribidi.sw.eoe
        endsubsys
        subsys hdr default
            id "headers, static library and pkg-config file"
            replaces self
            prereq ( brim_fribidi.sw.lib 1 maxint )
            exp brim_fribidi.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_fribidi.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_fribidi.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_fribidi.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_fribidi.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_fribidi.opt.dist
        endsubsys
    endimage
endproduct
