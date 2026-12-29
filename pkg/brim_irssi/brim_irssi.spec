# tardist 1.4.5-1
product brim_irssi
    id "irssi 1.4.5 text-mode IRC client"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "irssi, its Perl modules, the proxy module, help and themes"
            replaces self
            prereq (
                brim_glib.sw.lib 2026122407 maxint
                brim_gettext.sw.lib 2026122314 maxint
                brim_libressl.sw.lib 2026121611 maxint
                brim_ncurses.sw.lib 2026121921 maxint
                brim_utf8proc.sw.lib 1 maxint
                brim_perl.sw.eoe 2026121404 maxint
            )
            exp brim_irssi.sw.eoe
        endsubsys
        subsys hdr default
            id "headers and pkg-config file, to build modules"
            replaces self
            prereq (
                brim_irssi.sw.eoe 1 maxint
                brim_glib.sw.hdr 2026122407 maxint
            )
            exp brim_irssi.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_irssi.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_irssi.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_irssi.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_irssi.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_irssi.opt.dist
        endsubsys
    endimage
endproduct
