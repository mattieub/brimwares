# tardist 5.44.0-1
product brim_perl
    id "Perl 5.44.0 Programming Language"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "perl, its modules and tools"
            replaces self
            exp brim_perl.sw.eoe
        endsubsys
        subsys hdr default
            id "headers and libperl.a, to build XS modules"
            replaces self
            prereq ( brim_perl.sw.eoe 1 maxint )
            exp brim_perl.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_perl.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_perl.opt.relnotes
        endsubsys
        subsys patches
            id "MIPSpro and IRIX patches"
            replaces self
            exp brim_perl.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_perl.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_perl.opt.dist
        endsubsys
    endimage
endproduct
