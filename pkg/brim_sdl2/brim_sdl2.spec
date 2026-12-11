# tardist 2.32.8-1
product brim_sdl2
    id "SDL2 2.32.8 Simple DirectMedia Layer"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "SDL2 shared library"
            replaces self
            exp brim_sdl2.sw.lib
        endsubsys
        subsys hdr default
            id "header files, static helpers and sdl2-config"
            replaces self
            prereq ( brim_sdl2.sw.lib 1 maxint )
            exp brim_sdl2.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_sdl2.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX and MIPSpro patch"
            replaces self
            exp brim_sdl2.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_sdl2.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_sdl2.opt.dist
        endsubsys
    endimage
endproduct
