# tardist 10.49-1
product brim_pcre2
    id "PCRE2 10.49 Perl-Compatible Regular Expressions"
    image sw
        id "software"
        version 1
        order 9999
        subsys lib default
            id "shared libraries"
            replaces self
            exp brim_pcre2.sw.lib
        endsubsys
        subsys eoe default
            id "pcre2grep and pcre2test"
            replaces self
            prereq ( brim_pcre2.sw.lib 1 maxint )
            exp brim_pcre2.sw.eoe
        endsubsys
        subsys hdr default
            id "headers, static libraries, pcre2-config"
            replaces self
            prereq ( brim_pcre2.sw.lib 1 maxint )
            exp brim_pcre2.sw.hdr
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_pcre2.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_pcre2.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_pcre2.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_pcre2.opt.dist
        endsubsys
    endimage
endproduct
