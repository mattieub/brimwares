# tardist 1.51d.20240526-1
product brim_iortcw
    id "iortcw (git 438e7d4) Return to Castle Wolfenstein engine, single player"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "iowolfsp game client"
            replaces self
            prereq (
                brim_sdl2.sw.lib 2026121612 maxint
                brim_zlib.sw.lib 1 maxint
                brim_libjpeg.sw.lib 1 maxint
                brim_iortcw.sw.game 1 maxint
            )
            exp brim_iortcw.sw.eoe
        endsubsys
        subsys game default
            id "native main game modules"
            replaces self
            exp brim_iortcw.sw.game
        endsubsys
        subsys desktop default
            id "desktop icon (IRIX Interactive Desktop)"
            replaces self
            exp brim_iortcw.sw.desktop
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_iortcw.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX and MIPSpro patch"
            replaces self
            exp brim_iortcw.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_iortcw.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_iortcw.opt.dist
        endsubsys
    endimage
endproduct
