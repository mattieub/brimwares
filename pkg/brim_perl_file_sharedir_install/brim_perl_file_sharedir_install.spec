# tardist 0.14-1
product brim_perl_file_sharedir_install
    id "File::ShareDir::Install 0.14 Perl module"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "File::ShareDir::Install"
            replaces self
            prereq (
                brim_perl.sw.eoe 2026121404 maxint
            )
            exp brim_perl_file_sharedir_install.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_perl_file_sharedir_install.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_perl_file_sharedir_install.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_perl_file_sharedir_install.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_perl_file_sharedir_install.opt.dist
        endsubsys
    endimage
endproduct
