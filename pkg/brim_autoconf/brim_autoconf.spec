# tardist 2.73-1
product brim_autoconf
    id "GNU Autoconf 2.73"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "autoconf, autoheader, autoreconf, autom4te, autoscan, autoupdate, ifnames"
            replaces self
            prereq (
                brim_perl.sw.eoe 2026121404 maxint
                brim_m4.sw.eoe 2026121615 maxint
            )
            exp brim_autoconf.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_autoconf.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_autoconf.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_autoconf.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_autoconf.opt.dist
        endsubsys
    endimage
endproduct
