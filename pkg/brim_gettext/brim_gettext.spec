# tardist 1.0-1
product brim_gettext
    id "GNU gettext 1.0 Message Catalogs (libintl, msgfmt, xgettext)"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared libraries (libintl, libtextstyle, libgettextpo)"
            replaces self
            prereq (
                brim_libiconv.sw.lib 2026121423 maxint
                brim_ncurses.sw.lib 2026121921 maxint
            )
            exp brim_gettext.sw.lib
        endsubsys
        subsys eoe default
            id "gettext, ngettext, envsubst, msgfmt, xgettext, msgmerge..."
            replaces self
            prereq ( brim_gettext.sw.lib 1 maxint )
            exp brim_gettext.sw.eoe
        endsubsys
        subsys hdr default
            id "headers and static libraries"
            replaces self
            prereq ( brim_gettext.sw.lib 1 maxint )
            exp brim_gettext.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_gettext.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_gettext.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_gettext.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_gettext.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_gettext.opt.dist
        endsubsys
    endimage
endproduct
