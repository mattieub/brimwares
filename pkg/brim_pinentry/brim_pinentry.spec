# tardist 1.3.3-1
product brim_pinentry
    id "pinentry 1.3.3 passphrase dialogs of GnuPG"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "pinentry-curses and pinentry-tty"
            replaces self
            prereq (
                brim_libgpg_error.sw.lib 2026122922 maxint
                brim_libassuan.sw.lib 2026122922 maxint
                brim_ncurses.sw.lib 2026121921 maxint
                brim_ncurses.sw.terminfo 2026121921 maxint
                brim_libiconv.sw.lib 2026121423 maxint
            )
            exp brim_pinentry.sw.eoe
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_pinentry.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_pinentry.opt.patches
        endsubsys
        subsys src
            id "original source code and the dialog test"
            replaces self
            exp brim_pinentry.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_pinentry.opt.dist
        endsubsys
    endimage
endproduct
