# tardist 2.5.24-1
product brim_gnupg
    id "GnuPG 2.5.24 OpenPGP and S/MIME"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "gpg, gpgv, gpgsm, gpg-agent, dirmngr and the tools"
            replaces self
            prereq (
                brim_libgpg_error.sw.lib 2026122923 maxint
                brim_npth.sw.lib 2026122922 maxint
                brim_libassuan.sw.lib 2026122922 maxint
                brim_libksba.sw.lib 2026122922 maxint
                brim_libgcrypt.sw.lib 2026123001 maxint
                brim_ntbtls.sw.lib 2026123001 maxint
                brim_pinentry.sw.eoe 2026122922 maxint
                brim_sqlite.sw.lib 2026122004 maxint
                brim_zlib.sw.lib 2026121610 maxint
                brim_bzip2.sw.lib 1 maxint
                brim_readline.sw.lib 2026121922 maxint
                brim_gettext.sw.lib 2026122314 maxint
                brim_libiconv.sw.lib 2026121423 maxint
                brim_libressl.sw.lib 2026121611 maxint
                brim_bash.sw.eoe 2026121307 maxint
            )
            exp brim_gnupg.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_gnupg.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_gnupg.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patches"
            replaces self
            exp brim_gnupg.opt.patches
        endsubsys
        subsys src
            id "original source code and the test of the programs"
            replaces self
            exp brim_gnupg.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_gnupg.opt.dist
        endsubsys
    endimage
endproduct
