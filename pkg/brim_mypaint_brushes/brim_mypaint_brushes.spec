# tardist 1.3.1-1
product brim_mypaint_brushes
    id "mypaint-brushes 1.3.1, the brushes of libmypaint 1.x"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "the 177 brushes of MyPaint, in 6 groups"
            replaces self
            exp brim_mypaint_brushes.sw.eoe
        endsubsys
        subsys hdr default
            id "pkg-config file (mypaint-brushes-1.0)"
            replaces self
            prereq ( brim_mypaint_brushes.sw.eoe 1 maxint )
            exp brim_mypaint_brushes.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_mypaint_brushes.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_mypaint_brushes.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_mypaint_brushes.opt.dist
        endsubsys
    endimage
endproduct
