# tardist 9.5.0-1
product brim_gcc9
    id "GCC 9.5.0 C and C++ compilers"
    image sw
        id "software"
        version 1
        order 9999
        subsys gcc default
            id "GNU C compiler (with libgomp)"
            replaces self
            prereq ( brim_gcc.sw.binutils 2026121610 maxint )
            exp brim_gcc9.sw.gcc
        endsubsys
        subsys cxx default
            id "GNU C++ compiler and libstdc++"
            replaces self
            prereq ( brim_gcc9.sw.gcc 1 maxint )
            exp brim_gcc9.sw.cxx
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_gcc9.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_gcc9.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_gcc9.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_gcc9.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_gcc9.opt.dist
        endsubsys
    endimage
endproduct
