# tardist 2.37-1
product brim_dejavu
    id "DejaVu 2.37 TrueType fonts"
    image sw
        id "software"
        version 1
        order 9999
        subsys fonts default
            id "DejaVu Sans, Sans Mono and Serif fonts and their fontconfig rules"
            replaces self
            prereq ( brim_fontconfig.sw.lib 2026121920 maxint )
            exp brim_dejavu.sw.fonts
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_dejavu.opt.relnotes
        endsubsys
        subsys src
            id "original distribution (TrueType fonts)"
            replaces self
            exp brim_dejavu.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_dejavu.opt.dist
        endsubsys
    endimage
endproduct
