# tardist 2.5.1-1
product brim_shared_mime_info
    id "shared-mime-info 2.5.1 freedesktop.org MIME database"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "update-mime-database and the MIME database"
            replaces self
            prereq (
                brim_glib.sw.lib 2026122321 maxint
                brim_libxml2.sw.lib 2026122322 maxint
                brim_gettext.sw.lib 2026122314 maxint
            )
            exp brim_shared_mime_info.sw.eoe
        endsubsys
        subsys hdr default
            id "pkg-config file and ITS rules"
            replaces self
            prereq ( brim_shared_mime_info.sw.eoe 1 maxint )
            exp brim_shared_mime_info.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_shared_mime_info.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_shared_mime_info.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_shared_mime_info.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_shared_mime_info.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_shared_mime_info.opt.dist
        endsubsys
    endimage
endproduct
