# tardist 2.61-1
product brim_perl_xml_parser
    id "XML::Parser 2.61 Perl module"
    image sw
        id "software"
        version 1
        order 9999
        subsys eoe default
            id "XML::Parser (expat)"
            replaces self
            prereq (
                brim_perl.sw.eoe 2026121404 maxint
                brim_expat.sw.lib 2026122117 maxint
                brim_perl_file_sharedir.sw.eoe 2026122913 maxint
            )
            exp brim_perl_xml_parser.sw.eoe
        endsubsys
    endimage
    image man
        id "man pages"
        version 1
        order 9999
        subsys manpages default
            id "man pages"
            replaces self
            exp brim_perl_xml_parser.man.manpages
        endsubsys
    endimage
    image opt
        id "optional software"
        version 1
        order 9999
        subsys relnotes default
            id "release notes"
            replaces self
            exp brim_perl_xml_parser.opt.relnotes
        endsubsys
        subsys src
            id "original source code"
            replaces self
            exp brim_perl_xml_parser.opt.src
        endsubsys
        subsys dist
            id "distribution files"
            replaces self
            exp brim_perl_xml_parser.opt.dist
        endsubsys
    endimage
endproduct
