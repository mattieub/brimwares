# tardist 6.0-1
product brim_unzip
    id "UnZip 6.0 Info-ZIP zip extractor"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "unzip, zipinfo, funzip, unzipsfx, zipgrep"
            replaces self
            prereq ( brim_libiconv.sw.lib 1 maxint )
            exp brim_unzip.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_unzip.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_unzip.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_unzip.opt.patches
        endsubsys
        subsys src
            id "original source code and Debian patches"
            replaces self
            exp brim_unzip.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_unzip.opt.dist
        endsubsys
    endimage
endproduct
