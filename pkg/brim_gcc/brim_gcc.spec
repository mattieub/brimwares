# tardist 4.7.4-1
product brim_gcc
    id "GCC 4.7.4 C and C++ compilers, GNU binutils 2.23.1"
    image sw
        id "software"
        version 1
        order 9999
        subsys gcc default
            id "GNU C compiler (with libgomp)"
            replaces self
            prereq ( brim_gcc.sw.binutils 1 maxint )
            exp brim_gcc.sw.gcc
        endsubsys
        subsys cxx default
            id "GNU C++ compiler and libstdc++"
            replaces self
            prereq ( brim_gcc.sw.gcc 1 maxint )
            exp brim_gcc.sw.cxx
        endsubsys
        subsys binutils default
            id "GNU as and binary utilities (no ld)"
            replaces self
            exp brim_gcc.sw.binutils
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_gcc.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_gcc.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_gcc.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_gcc.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_gcc.opt.dist
        endsubsys
    endimage
endproduct
