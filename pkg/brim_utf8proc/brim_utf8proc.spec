# tardist 2.12.0-1
product brim_utf8proc
    id "utf8proc 2.12.0 Unicode Processing Library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared library"
            replaces self
            exp brim_utf8proc.sw.lib
        endsubsys
        subsys hdr default
            id "header and static library"
            replaces self
            prereq ( brim_utf8proc.sw.lib 1 maxint )
            exp brim_utf8proc.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_utf8proc.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_utf8proc.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_utf8proc.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_utf8proc.opt.dist
        endsubsys
    endimage
endproduct
