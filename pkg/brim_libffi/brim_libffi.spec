# tardist 3.8.3-1
product brim_libffi
    id "libffi 3.8.3 Foreign Function Interface Library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            exp brim_libffi.sw.lib
        endsubsys
        subsys hdr default
            id "headers, static library and pkg-config"
            replaces self
            prereq ( brim_libffi.sw.lib 1 maxint )
            exp brim_libffi.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages and info"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_libffi.man.manpages
        endsubsys
        subsys info
            id "info manuals"
            replaces self
            exp brim_libffi.man.info
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libffi.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_libffi.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_libffi.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libffi.opt.dist
        endsubsys
    endimage
endproduct
