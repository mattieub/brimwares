# tardist 0.51.0-1
product brim_intltool
    id "intltool 0.51.0 translation tools"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "intltool-merge, -extract, -update, intltoolize"
            replaces self
            prereq (
                brim_perl.sw.eoe 2026121404 maxint
                brim_perl_xml_parser.sw.eoe 2026122913 maxint
                brim_gettext.sw.eoe 2026122314 maxint
            )
            exp brim_intltool.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_intltool.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_intltool.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_intltool.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_intltool.opt.dist
        endsubsys
    endimage
endproduct
