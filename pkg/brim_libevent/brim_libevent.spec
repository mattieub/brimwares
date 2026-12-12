# tardist 2.1.13-1
product brim_libevent
    id "libevent 2.1.13 Event Notification Library"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared libraries"
            replaces self
            exp brim_libevent.sw.lib
        endsubsys
        subsys hdr default
            id "headers and static libraries"
            replaces self
            prereq ( brim_libevent.sw.lib 1 maxint )
            exp brim_libevent.sw.hdr
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_libevent.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_libevent.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_libevent.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_libevent.opt.dist
        endsubsys
    endimage
endproduct
