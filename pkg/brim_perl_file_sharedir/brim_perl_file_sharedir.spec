# tardist 1.118-1
product brim_perl_file_sharedir
    id "File::ShareDir 1.118 Perl module"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "File::ShareDir"
            replaces self
            prereq (
                brim_perl.sw.eoe 2026121404 maxint
                brim_perl_class_inspector.sw.eoe 2026122913 maxint
            )
            exp brim_perl_file_sharedir.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_perl_file_sharedir.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_perl_file_sharedir.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_perl_file_sharedir.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_perl_file_sharedir.opt.dist
        endsubsys
    endimage
endproduct
