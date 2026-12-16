# tardist 2.7.22-1
product brim_flex
    id "flex 2.7.22"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "flex (flex, flex++, libfl.a, FlexLexer.h)"
            replaces self
            prereq ( brim_m4.sw.eoe 2026121615 maxint )
            exp brim_flex.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_flex.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_flex.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_flex.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_flex.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_flex.opt.dist
        endsubsys
    endimage
endproduct
