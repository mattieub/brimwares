# tardist 1.36-1
product brim_perl_class_inspector
    id "Class::Inspector 1.36 Perl module"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "Class::Inspector"
            replaces self
            prereq (
                brim_perl.sw.eoe 2026121404 maxint
            )
            exp brim_perl_class_inspector.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_perl_class_inspector.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_perl_class_inspector.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_perl_class_inspector.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_perl_class_inspector.opt.dist
        endsubsys
    endimage
endproduct
