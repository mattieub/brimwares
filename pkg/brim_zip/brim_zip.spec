# tardist 3.0-1
product brim_zip
    id "Zip 3.0 Info-ZIP zip archiver"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "zip, zipcloak, zipnote, zipsplit"
            replaces self
            exp brim_zip.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_zip.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_zip.opt.relnotes
        endsubsys
        subsys patches
            id "IRIX patch"
            replaces self
            exp brim_zip.opt.patches
        endsubsys
        subsys src
            id "original source code and Debian patches"
            replaces self
            exp brim_zip.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_zip.opt.dist
        endsubsys
    endimage
endproduct
