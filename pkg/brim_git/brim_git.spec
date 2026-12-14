# tardist 2.56.1-1
product brim_git
    id "git 2.56.1 distributed version control system"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "git and its commands"
            replaces self
            prereq (
                brim_bash.sw.eoe 1 maxint
                brim_less.sw.eoe 1 maxint
                brim_curl.sw.lib 1 maxint
                brim_zlib.sw.lib 1 maxint
                brim_pcre2.sw.lib 1 maxint
                brim_libiconv.sw.lib 2026121423 maxint
            )
            exp brim_git.sw.eoe
        endsubsys
        subsys perl default
            id "git commands in Perl (send-email, svn, cvs...)"
            replaces self
            prereq (
                brim_git.sw.eoe 1 maxint
                brim_perl.sw.eoe 1 maxint
            )
            exp brim_git.sw.perl
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_git.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_git.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_git.opt.patches
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_git.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_git.opt.dist
        endsubsys
    endimage
endproduct
