# tardist 1.36.20261104-2
product brim_ioquake3
    id "ioquake3 (git 52088b9) Quake III Arena engine"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "ioquake3 game client"
            replaces self
            prereq (
                brim_sdl2.sw.lib 2026121612 maxint
                brim_curl.sw.lib 1 maxint
                brim_ioquake3.sw.game 1 maxint
            )
            exp brim_ioquake3.sw.eoe
        endsubsys
        subsys server default
            id "ioq3ded dedicated server"
            replaces self
            prereq ( brim_ioquake3.sw.game 1 maxint )
            exp brim_ioquake3.sw.server
        endsubsys
        subsys game default
            id "native baseq3 game modules"
            replaces self
            exp brim_ioquake3.sw.game
        endsubsys
        subsys desktop default
            id "desktop icons (IRIX Interactive Desktop)"
            replaces self
            exp brim_ioquake3.sw.desktop
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_ioquake3.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX and MIPSpro patch"
            replaces self
            exp brim_ioquake3.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_ioquake3.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_ioquake3.opt.dist
        endsubsys
    endimage
endproduct
