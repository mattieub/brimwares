# tardist 1.2.78-2
product brim_sdl12compat
    id "sdl12-compat 1.2.78 SDL 1.2 API over SDL2"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "SDL 1.2 shared library (runs on brim_sdl2)"
            replaces self
            prereq ( brim_sdl2.sw.lib 2026121612 maxint )
            exp brim_sdl12compat.sw.lib
        endsubsys
        subsys hdr default
            id "SDL 1.2 header files, SDLmain and sdl-config"
            replaces self
            prereq ( brim_sdl12compat.sw.lib 1 maxint )
            exp brim_sdl12compat.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_sdl12compat.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX and MIPSpro patch"
            replaces self
            exp brim_sdl12compat.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_sdl12compat.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_sdl12compat.opt.dist
        endsubsys
    endimage
endproduct
